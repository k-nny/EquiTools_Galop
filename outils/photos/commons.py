#!/usr/bin/env python3
"""Recherche et téléchargement de photos sous licence libre sur Wikimedia
Commons, avec leurs crédits.

Seules les licences qui permettent un usage commercial avec attribution sont
acceptées (domaine public, CC0, CC BY, CC BY-SA). Le crédit (auteur, licence,
lien) est enregistré dans assets/photos/credits.json et affiché sous chaque
photo dans l'app.

    python3 outils/photos/commons.py categorie "Bay horses" 30   # liste
    python3 outils/photos/commons.py apercu "File:..." ...       # vignettes
    python3 outils/photos/commons.py prendre nom "File:..."      # télécharge
"""
import io
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image

RACINE = Path(__file__).resolve().parents[2]
PHOTOS = RACINE / 'assets' / 'photos'
CREDITS = PHOTOS / 'credits.json'
API = 'https://commons.wikimedia.org/w/api.php'
ENTETES = {'User-Agent': 'EquiToolsGalop/1.0 (application de révision des Galops ; reprisedressage@gmail.com)'}
LICENCES_OK = re.compile(r'^(public domain|pd|cc0|cc[- ]by(-sa)?[- ]?[0-9.]*)', re.I)

_dernier = 0.0


def appeler(url, essais=5):
    """GET avec une pause entre deux appels et des reprises si Commons
    demande de ralentir (429 ou « too busy »)."""
    global _dernier
    for i in range(essais):
        attente = 3.0 - (time.time() - _dernier)
        if attente > 0:
            time.sleep(attente)
        _dernier = time.time()
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=ENTETES), timeout=40) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and i < essais - 1:
                time.sleep(15 * (i + 1))
                continue
            raise
    raise RuntimeError('Commons ne répond pas')


def api(**params):
    params.setdefault('format', 'json')
    donnees = json.loads(appeler(API + '?' + urllib.parse.urlencode(params)))
    if 'error' in donnees:
        raise RuntimeError(donnees['error'].get('info'))
    return donnees


def fichiers_de(categorie, n=30):
    d = api(action='query', list='categorymembers', cmtitle=f'Category:{categorie}', cmtype='file', cmlimit=n)
    return [m['title'] for m in d['query']['categorymembers'] if re.search(r'\.(jpe?g|png)$', m['title'], re.I)]


# Largeurs de vignettes que Commons garde en cache (https://w.wiki/GHai) :
# demander une autre largeur est limité plus sévèrement.
LARGEURS_STANDARD = [120, 250, 330, 500, 960, 1280, 1920]


def infos(titres, largeur=1000):
    """Métadonnées (licence, auteur) et URL d'une vignette d'au moins
    [largeur] px, dans une largeur standard de Commons."""
    largeur = next((l for l in LARGEURS_STANDARD if l >= largeur), LARGEURS_STANDARD[-1])
    d = api(action='query', titles='|'.join(titres), prop='imageinfo',
            iiprop='url|extmetadata|size|user', iiurlwidth=largeur)
    resultat = {}
    for page in d['query']['pages'].values():
        ii = (page.get('imageinfo') or [None])[0]
        if not ii:
            continue
        meta = ii.get('extmetadata', {})

        def champ(nom):
            return re.sub(r'<[^>]+>', '', meta.get(nom, {}).get('value', '')).strip()

        resultat[page['title']] = {
            'vignette': ii.get('thumburl') or ii['url'],
            'page': ii.get('descriptionurl'),
            # « Own work » veut dire : l'auteur est la personne qui a déposé le fichier.
            'auteur': (champ('Artist') if champ('Artist') and 'own work' not in champ('Artist').lower()
                       else ii.get('user') or 'Auteur inconnu'),
            'licence': champ('LicenseShortName'),
            'lien_licence': champ('LicenseUrl'),
            'largeur': ii.get('width'),
            'hauteur': ii.get('height'),
        }
    return resultat


def licence_ok(info):
    return bool(LICENCES_OK.match(info['licence'] or ''))


def telecharger(titre, nom, largeur=1000, qualite=80):
    info = infos([titre], largeur)[titre]
    if not licence_ok(info):
        raise SystemExit(f'{titre} : licence refusée ({info["licence"]})')
    img = Image.open(io.BytesIO(appeler(info['vignette']))).convert('RGB')
    if img.width > largeur:
        img = img.resize((largeur, round(img.height * largeur / img.width)), Image.LANCZOS)
    PHOTOS.mkdir(parents=True, exist_ok=True)
    img.save(PHOTOS / f'{nom}.jpg', quality=qualite, optimize=True, progressive=True)
    credits = json.loads(CREDITS.read_text(encoding='utf-8')) if CREDITS.exists() else {}
    auteur = re.sub(r'\s*\([^)]*\)', '', re.sub(r'\s+', ' ', info['auteur'])).strip()[:120]
    credits[nom] = {
        'auteur': auteur,
        'licence': info['licence'],
        'lien_licence': info['lien_licence'],
        'source': info['page'],
        'fichier': titre,
        'largeur': img.width,
        'hauteur': img.height,
    }
    CREDITS.write_text(json.dumps(dict(sorted(credits.items())), ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{nom}.jpg : {img.width}×{img.height}, {auteur}, {info["licence"]}')


if __name__ == '__main__':
    commande = sys.argv[1]
    if commande == 'categorie':
        for t in fichiers_de(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 30):
            print(t)
    elif commande == 'prendre':
        telecharger(sys.argv[3], sys.argv[2])
