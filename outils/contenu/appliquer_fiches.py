#!/usr/bin/env python3
"""Applique les fiches rédigées dans outils/contenu/fiches/galopN.md aux
fichiers assets/contenu/galopN.json, et les vérifie.

Format des sources : chaque fiche commence par une ligne « @@ <id> », suivie
de son texte (syntaxe des fiches : ##, -, >, !, 1., **gras**). Pour une fiche
existante, seul le champ `contenu` est remplacé. Une nouvelle fiche s'écrit
« @@ <id> | <domaine> | <titre> » : elle est ajoutée à la fin, au rang suivant.

Usage, depuis la racine du projet :
    python3 outils/contenu/appliquer_fiches.py          # applique et vérifie
    python3 outils/contenu/appliquer_fiches.py --verif  # vérifie seulement
"""
import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
SOURCES = RACINE / 'outils' / 'contenu' / 'fiches'
CONTENU = RACINE / 'assets' / 'contenu'

ENTETES = {}  # nouvelles fiches : id -> domaine et titre
LONGUEUR_MIN = 1300  # caractères, marques de gras retirées (environ le double des premières fiches)


def lire_sources(chemin):
    fiches, courant, lignes = {}, None, []
    for ligne in chemin.read_text(encoding='utf-8').splitlines():
        if ligne.startswith('@@ '):
            if courant:
                fiches[courant] = '\n'.join(lignes).strip()
            champs = [c.strip() for c in ligne[3:].split('|')]
            courant, lignes = champs[0], []
            if len(champs) == 3:
                ENTETES[courant] = {'domaine': champs[1], 'titre': champs[2]}
            if courant in fiches:
                raise SystemExit(f'{chemin.name} : fiche en double {courant}')
        else:
            lignes.append(ligne)
    if courant:
        fiches[courant] = '\n'.join(lignes).strip()
    return fiches


def problemes(fid, texte):
    """Mêmes règles que test/contenu/contenu_test.dart (fiches riches).
    Un paragraphe suivi d'une liste sans ligne vide s'affiche bien : l'appli
    sépare les lignes de nature différente (voir lib/domain/bloc_fiche.dart)."""
    p = []
    brut = texte.replace('**', '')
    if len(brut) < LONGUEUR_MIN:
        p.append(f'trop courte ({len(brut)} < {LONGUEUR_MIN})')
    if texte.count('\n## ') < 2:
        p.append('moins de 2 intertitres')
    if not re.search(r'(^|\n)> ', texte):
        p.append('pas d\'encadré « À retenir »')
    if texte.count('**') % 2:
        p.append('marque de gras ** non fermée')
    return p


def main():
    verif_seule = '--verif' in sys.argv
    erreurs = 0
    for json_path in sorted(CONTENU.glob('galop*.json')):
        donnees = json.loads(json_path.read_text(encoding='utf-8'))
        source = SOURCES / (json_path.stem + '.md')
        nouvelles = lire_sources(source) if source.exists() else {}
        ids = {f['id'] for f in donnees['fiches']}
        for nouvel_id in [i for i in nouvelles if i not in ids]:
            if nouvel_id not in ENTETES:
                print(f'{source.name} : fiche inconnue {nouvel_id} (domaine et titre manquants)')
                erreurs += 1
            elif not verif_seule:
                donnees['fiches'].append({
                    'id': nouvel_id,
                    'domaine': ENTETES[nouvel_id]['domaine'],
                    'titre': ENTETES[nouvel_id]['titre'],
                    'rang': len(donnees['fiches']) + 1,
                    'contenu': '',
                })
                ids.add(nouvel_id)
        if not verif_seule:
            for f in donnees['fiches']:
                if f['id'] in nouvelles:
                    f['contenu'] = nouvelles[f['id']]
            json_path.write_text(json.dumps(donnees, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        longueurs = []
        for f in donnees['fiches']:
            longueurs.append(len(f['contenu'].replace('**', '')))
            for pb in problemes(f['id'], f['contenu']):
                print(f'{json_path.name} {f["id"]} : {pb}')
                erreurs += 1
        print(f'{json_path.name} : {len(donnees["fiches"])} fiches, '
              f'{min(longueurs)} à {max(longueurs)} caractères (moyenne {sum(longueurs) // len(longueurs)})')
    if erreurs:
        raise SystemExit(f'{erreurs} problème(s)')


if __name__ == '__main__':
    main()
