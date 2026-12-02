"""Applique les pièges réécrits (outils/contenu/pieges/galopN.json) aux
questions de assets/contenu/galopN.json.

Pour chaque question listée : la bonne réponse reste la même (ou est
remplacée par « bonne » si donnée), tous les anciens leurres sont remplacés
par « pieges ». Les explications et les variantes d'énoncé ne changent pas.

Usage : python3 outils/contenu/appliquer_pieges.py 1 2 3 …
"""
import json
import os
import sys

RACINE = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..'))

for n in sys.argv[1:]:
    chemin = os.path.join(RACINE, 'assets', 'contenu', f'galop{n}.json')
    pieges = json.load(open(os.path.join(os.path.dirname(__file__), 'pieges', f'galop{n}.json'), encoding='utf-8'))
    contenu = json.load(open(chemin, encoding='utf-8'))
    vus = set()
    for q in contenu['questions']:
        if q['id'] not in pieges:
            continue
        p = pieges[q['id']]
        assert q['type'] == 'qcm' and len(q['bonne_reponse']) == 1, q['id']
        bonne = p.get('bonne', q['choix'][q['bonne_reponse'][0]])
        assert len(p['pieges']) >= 4 and len(set(p['pieges'])) == len(p['pieges']) and bonne not in p['pieges'], q['id']
        q['choix'] = [bonne, *p['pieges']]
        q['bonne_reponse'] = [0]
        vus.add(q['id'])
    manquants = set(pieges) - vus
    assert not manquants, f'identifiants inconnus : {manquants}'
    with open(chemin, 'w', encoding='utf-8') as f:
        json.dump(contenu, f, ensure_ascii=False, indent=2)
        f.write('\n')
    print(f'Galop {n} : {len(vus)} questions mises à jour')
