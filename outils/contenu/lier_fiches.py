#!/usr/bin/env python3
"""Relie chaque question à la fiche qui l'explique (champ « fiche ») : c'est
la fiche ouverte par le bouton « Revoir la fiche » après une erreur.

Le lien est trouvé par les mots en commun (énoncé, bonne réponse et
explication contre titre et texte de la fiche), dans le même domaine de
préférence. Un lien déjà écrit à la main (champ « fiche » présent et
« fiche_auto » absent) n'est pas touché. Les liens trop incertains sont
laissés vides et listés.

    python3 outils/contenu/lier_fiches.py
"""
import json
import math
import re
import unicodedata
from collections import Counter
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
CONTENU = RACINE / 'assets' / 'contenu'

VIDES = set('''alors aussi autre autres avant avec avoir bien cette celle celui chaque comme dans depuis donc elle elles
entre etre faire fait faut leur leurs lorsque mais meme moins notre nous plus pour pourquoi quand quel quelle quelles quels
sans selon sont sous tout toute toutes tous tres votre vous cheval chevaux cavalier cavaliers parce peut doit dont celui
quoi aucun aucune avant apres jamais toujours souvent encore deja ainsi juste'''.split())


def mots(texte):
    t = unicodedata.normalize('NFD', texte.lower())
    t = ''.join(c for c in t if unicodedata.category(c) != 'Mn')
    liste = []
    for m in re.findall(r'[a-z]{4,}', t):
        if m in VIDES:
            continue
        # Racine grossière : pluriels et terminaisons fréquentes.
        for fin in ('ements', 'ement', 'ations', 'ation', 'euses', 'euse', 'eurs', 'eur', 'es', 's', 'e'):
            if m.endswith(fin) and len(m) - len(fin) >= 4:
                m = m[: -len(fin)]
                break
        liste.append(m)
    return liste


MANUELS = json.loads((Path(__file__).parent / 'liens_manuels.json').read_text(encoding='utf-8'))


def main():
    incertaines = 0
    for chemin in sorted(CONTENU.glob('galop*.json')):
        donnees = json.loads(chemin.read_text(encoding='utf-8'))
        fiches = donnees['fiches']
        sacs = {f['id']: Counter(mots(f['titre']) * 4 + mots(f['contenu'])) for f in fiches}
        # Poids des mots : rares dans les fiches = plus parlants (idf).
        df = Counter(m for sac in sacs.values() for m in sac)
        idf = {m: math.log(1 + len(fiches) / n) for m, n in df.items()}
        liees = 0
        for q in donnees['questions']:
            if q['id'] in MANUELS:
                q['fiche'] = MANUELS[q['id']]
                q.pop('fiche_auto', None)
                continue
            if q.get('fiche') and not q.get('fiche_auto'):
                continue
            texte = ' '.join([q['enonce'], ' '.join(q.get('choix', [])) if q['type'] in ('ordre', 'vrai_faux') else (q['choix'][q.get('bonne_reponse', [0])[0]] if q.get('choix') else ''), q.get('explication', '')])
            requete = Counter(mots(texte))
            scores = []
            for f in fiches:
                sac = sacs[f['id']]
                s = sum(min(n, 3) * idf.get(m, 0) * (1 + math.log(sac[m])) for m, n in requete.items() if m in sac)
                if f['domaine'] == q['domaine']:
                    s *= 1.25
                scores.append((s, f['id']))
            scores.sort(reverse=True)
            meilleur, second = scores[0], scores[1]
            if meilleur[0] >= 6 and meilleur[0] >= 1.12 * second[0]:
                q['fiche'] = meilleur[1]
                q['fiche_auto'] = True
                liees += 1
            else:
                q.pop('fiche', None)
                q.pop('fiche_auto', None)
                incertaines += 1
        chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        total = sum(1 for q in donnees['questions'] if q.get('fiche'))
        print(f'{chemin.name} : {total}/{len(donnees["questions"])} questions reliées à une fiche ({liees} automatiquement)')
    print(f'{incertaines} questions sans fiche (lien trop incertain)')


if __name__ == '__main__':
    main()
