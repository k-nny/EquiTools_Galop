"""Repère les QCM où la bonne réponse se devine à sa longueur.

Usage : python3 outils/verifier_longueurs.py
Critère : la bonne réponse est la plus longue de toutes, au moins 1,4 fois la
longueur moyenne des leurres et au moins 12 caractères de plus.
"""
import glob
import json
import statistics

signalees = []
total = 0
for fichier in sorted(glob.glob('assets/contenu/galop*.json')):
    for q in json.load(open(fichier, encoding='utf-8'))['questions']:
        if q['type'] not in ('qcm', 'figure'):
            continue
        total += 1
        bonnes = set(q['bonne_reponse'])
        longueur_bonne = max(len(q['choix'][i]) for i in bonnes)
        leurres = [len(c) for i, c in enumerate(q['choix']) if i not in bonnes]
        moyenne = statistics.mean(leurres)
        if longueur_bonne > max(leurres) and longueur_bonne >= 1.4 * moyenne and longueur_bonne - moyenne >= 12:
            signalees.append((q['id'], longueur_bonne, round(moyenne)))

for identifiant, bonne, moyenne in signalees:
    print(f'{identifiant:40} bonne réponse {bonne} car. / leurres {moyenne} car. en moyenne')
print(f'\n{len(signalees)} QCM sur {total} à rééquilibrer.')
