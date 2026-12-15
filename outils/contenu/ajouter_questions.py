#!/usr/bin/env python3
"""Ajoute (ou met à jour) les questions rédigées dans
outils/contenu/questions/galopN.txt aux fichiers assets/contenu/galopN.json.

Format des sources, une question par paragraphe (ligne vide entre deux) :

    qcm | g1-id | domaine | difficulte | Énoncé
    + bonne réponse
    - mauvaise réponse (au moins 3, idéalement 5 : l'app en tire 3)
    = explication
    ~ autre formulation de l'énoncé (facultatif, répétable)

    vf | g1-id | domaine | difficulte | Affirmation | V (ou F)
    = explication

    ordre | g1-id | domaine | difficulte | Énoncé
    + premier élément
    + deuxième élément…
    = explication

Domaines : connaissance_cheval, soins_cheval, pratique_a_pied,
pratique_a_cheval, connaissances_generales.

Les règles des tests de contenu sont vérifiées ici aussi (préfixe, ids,
doublons, longueur de la bonne réponse). Usage, depuis la racine :
    python3 outils/contenu/ajouter_questions.py
"""
import json
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
SOURCES = RACINE / 'outils' / 'contenu' / 'questions'
CONTENU = RACINE / 'assets' / 'contenu'
DOMAINES = {'connaissance_cheval', 'soins_cheval', 'pratique_a_pied', 'pratique_a_cheval', 'connaissances_generales'}


def lire(chemin, niveau):
    questions = []
    for bloc in re.split(r'\n\s*\n', chemin.read_text(encoding='utf-8').strip()):
        lignes = [l.rstrip() for l in bloc.strip().split('\n') if l.strip() and not l.startswith('#')]
        if not lignes:
            continue
        tete = [c.strip() for c in lignes[0].split('|')]
        genre, qid, domaine, diff = tete[:4]
        def err(m):
            raise SystemExit(f'{chemin.name} {qid} : {m}')
        if not re.fullmatch(r'[a-z0-9-]+', qid) or not qid.startswith(f'g{niveau}-'):
            err('identifiant invalide')
        if domaine not in DOMAINES:
            err(f'domaine inconnu {domaine}')
        q = {'id': qid, 'domaine': domaine, 'enonce': tete[4], 'difficulte': int(diff)}
        bonnes = [l[2:].strip() for l in lignes[1:] if l.startswith('+ ')]
        mauvaises = [l[2:].strip() for l in lignes[1:] if l.startswith('- ')]
        expl = [l[2:].strip() for l in lignes[1:] if l.startswith('= ')]
        variantes = [l[2:].strip() for l in lignes[1:] if l.startswith('~ ')]
        if len(expl) != 1:
            err('il faut une explication (=)')
        q['explication'] = expl[0]
        if genre == 'qcm':
            if len(bonnes) != 1 or len(mauvaises) < 3:
                err('un QCM a 1 bonne réponse (+) et au moins 3 mauvaises (-)')
            q.update(type='qcm', choix=bonnes + mauvaises, bonne_reponse=[0])
        elif genre == 'vf':
            if tete[5] not in ('V', 'F'):
                err('vf : V ou F attendu')
            q.update(type='vrai_faux', bonne_reponse=[0 if tete[5] == 'V' else 1])
        elif genre == 'ordre':
            if len(bonnes) < 3:
                err('ordre : au moins 3 éléments (+)')
            q.update(type='ordre', choix=bonnes)
        else:
            err(f'type inconnu {genre}')
        if variantes:
            q['variantes'] = variantes
        if 'choix' in q and len(set(q['choix'])) != len(q['choix']):
            err('choix en double')
        # Ordre des clés comme dans les fichiers existants.
        ordre_cles = ['id', 'domaine', 'type', 'enonce', 'choix', 'bonne_reponse', 'explication', 'difficulte', 'variantes']
        questions.append({k: q[k] for k in ordre_cles if k in q})
    return questions


def se_repere(q):
    """Même règle que le test « La bonne réponse ne se devine pas à sa longueur »."""
    bonne = len(q['choix'][0])
    leurres = [len(c) for c in q['choix'][1:]]
    moyenne = sum(leurres) / len(leurres)
    return bonne > max(leurres) and bonne >= 1.4 * moyenne and bonne - moyenne >= 12


def main():
    erreurs = 0
    for source in sorted(SOURCES.glob('galop*.txt')):
        niveau = int(source.stem[5:])
        chemin = CONTENU / f'galop{niveau}.json'
        donnees = json.loads(chemin.read_text(encoding='utf-8'))
        nouvelles = lire(source, niveau)
        ids = [q['id'] for q in nouvelles]
        if len(ids) != len(set(ids)):
            raise SystemExit(f'{source.name} : identifiant en double')
        existantes = {q['id']: i for i, q in enumerate(donnees['questions'])}
        ajoutees = 0
        for q in nouvelles:
            if q['id'] in existantes:
                ancienne = donnees['questions'][existantes[q['id']]]
                # Le lien vers la fiche (lier_fiches.py) n'est pas dans le .txt : on le garde.
                for cle in ('fiche', 'fiche_auto'):
                    if cle in ancienne and cle not in q:
                        q[cle] = ancienne[cle]
                donnees['questions'][existantes[q['id']]] = q
            else:
                donnees['questions'].append(q)
                ajoutees += 1
        # Les questions illustrées partagent leur énoncé : c'est l'image qui change.
        enonces = [q['enonce'] for q in donnees['questions'] if 'illustration' not in q]
        for e in set(enonces):
            if enonces.count(e) > 1:
                print(f'{chemin.name} : énoncé en double « {e[:60]} »')
                erreurs += 1
        qcm = [q for q in donnees['questions'] if q['type'] == 'qcm']
        for q in qcm:
            if se_repere(q):
                print(f'{chemin.name} {q["id"]} : la bonne réponse se repère à sa longueur')
                erreurs += 1
        plus_longue = sum(1 for q in qcm if all(len(c) <= len(q['choix'][q['bonne_reponse'][0]]) for c in q['choix']))
        part = plus_longue / len(qcm)
        if part >= 0.45:
            print(f'{chemin.name} : bonne réponse la plus longue dans {part:.0%} des QCM')
            erreurs += 1
        chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        print(f'{chemin.name} : +{ajoutees} questions, {len(donnees["questions"])} au total '
              f'(bonne réponse la plus longue : {part:.0%})')
    if erreurs:
        raise SystemExit(f'{erreurs} problème(s)')


if __name__ == '__main__':
    main()
