#!/usr/bin/env python3
"""Génère les questions illustrées par les schémas d'assets/schemas/ :

- « Touche le garrot » : questions de type zone (le cavalier touche le
  schéma ; sur le cheval, chaque partie est délimitée par un polygone,
  ailleurs la zone ronde la plus proche du doigt est retenue) ;
- « Comment s'appelle la partie marquée ? » : QCM avec un repère « ? » ;
- robes, marques blanches, obstacles et aplombs : QCM sur un dessin.

Les questions générées ont un identifiant en « -sch- » : elles sont
supprimées puis recréées à chaque lancement (le reste du contenu n'est pas
touché). Les repères viennent de assets/schemas/schemas.json, écrit par
outils/schemas/generer_schemas.py.

    python3 outils/contenu/questions_schemas.py
"""
import json
import random
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
CONTENU = RACINE / 'assets' / 'contenu'
SCHEMAS = json.loads((RACINE / 'assets' / 'schemas' / 'schemas.json').read_text(encoding='utf-8'))

# Noms affichés des repères, avec l'article pour les énoncés « Touche … ».
NOMS = {
    'nuque': ('la nuque', 'Nuque'), 'toupet': ('le toupet', 'Toupet'), 'front': ('le front', 'Front'),
    'chanfrein': ('le chanfrein', 'Chanfrein'), 'naseaux': ('les naseaux', 'Naseaux'), 'bouche': ('la bouche', 'Bouche'),
    'ganache': ('la ganache', 'Ganache'), 'encolure': ('l’encolure', 'Encolure'), 'criniere': ('la crinière', 'Crinière'),
    'garrot': ('le garrot', 'Garrot'), 'dos': ('le dos', 'Dos'), 'rein': ('le rein', 'Rein'), 'croupe': ('la croupe', 'Croupe'),
    'hanche': ('la hanche', 'Hanche'), 'queue': ('la queue', 'Queue'), 'fesse': ('la fesse', 'Fesse'),
    'cuisse': ('la cuisse', 'Cuisse'), 'grasset': ('le grasset', 'Grasset'), 'flanc': ('le flanc', 'Flanc'),
    'ventre': ('le ventre', 'Ventre'), 'passage_de_sangle': ('le passage de sangle', 'Passage de sangle'),
    'poitrail': ('le poitrail', 'Poitrail'), 'epaule': ('l’épaule', 'Épaule'), 'coude': ('le coude', 'Coude'),
    'avant_bras': ('l’avant-bras', 'Avant-bras'), 'genou': ('le genou', 'Genou'),
    'canon_anterieur': ('le canon de l’antérieur', 'Canon'), 'boulet_anterieur': ('le boulet de l’antérieur', 'Boulet'),
    'paturon_anterieur': ('le paturon', 'Paturon'), 'sabot_anterieur': ('le sabot', 'Sabot'),
    'jambe': ('la jambe', 'Jambe'), 'jarret': ('le jarret', 'Jarret'),
    'canon_posterieur': ('le canon du postérieur', 'Canon'), 'boulet_posterieur': ('le boulet du postérieur', 'Boulet'),
    'sabot_posterieur': ('le sabot du postérieur', 'Sabot'),
    # Pied vu de dessous
    'pince': ('la pince', 'Pince'), 'quartier': ('le quartier', 'Quartier'), 'talon': ('le talon', 'Talon'),
    'paroi': ('la paroi', 'Paroi'), 'ligne_blanche': ('la ligne blanche', 'Ligne blanche'), 'sole': ('la sole', 'Sole'),
    'fourchette': ('la fourchette', 'Fourchette'), 'lacune': ('une lacune', 'Lacune'),
    # Selle
    'pommeau': ('le pommeau', 'Pommeau'), 'siege': ('le siège', 'Siège'), 'troussequin': ('le troussequin', 'Troussequin'),
    'quartier_selle': ('le quartier', 'Quartier'), 'etrier': ('l’étrier', 'Étrier'), 'sangle': ('la sangle', 'Sangle'),
    'tapis': ('le tapis', 'Tapis'), 'etriviere': ('l’étrivière', 'Étrivière'),
    # Filet
    'tetiere': ('la têtière', 'Têtière'), 'frontal': ('le frontal', 'Frontal'), 'montant': ('le montant', 'Montant'),
    'sous_gorge': ('la sous-gorge', 'Sous-gorge'), 'muserolle': ('la muserolle', 'Muserolle'), 'mors': ('le mors', 'Mors'),
    'renes': ('les rênes', 'Rênes'),
}

# Leurres proches pour nommer un repère : des parties voisines ou souvent
# confondues (en plus des autres repères du même schéma).
CONFUSIONS = {
    'garrot': ['Nuque', 'Rein', 'Encolure', 'Dos', 'Épaule'],
    'croupe': ['Rein', 'Hanche', 'Fesse', 'Dos', 'Cuisse'],
    'toupet': ['Crinière', 'Front', 'Nuque', 'Chanfrein', 'Ganache'],
    'poitrail': ['Épaule', 'Passage de sangle', 'Encolure', 'Coude', 'Ventre'],
    'ventre': ['Flanc', 'Passage de sangle', 'Poitrail', 'Rein', 'Grasset'],
    'epaule': ['Poitrail', 'Garrot', 'Bras', 'Encolure', 'Coude'],
    'flanc': ['Ventre', 'Rein', 'Hanche', 'Dos', 'Cuisse'],
    'ganache': ['Joue', 'Nuque', 'Chanfrein', 'Gorge', 'Naseaux'],
    'chanfrein': ['Front', 'Naseaux', 'Ganache', 'Toupet', 'Bout du nez'],
    'nuque': ['Garrot', 'Toupet', 'Crinière', 'Front', 'Gorge'],
    'rein': ['Dos', 'Croupe', 'Flanc', 'Hanche', 'Garrot'],
    'hanche': ['Grasset', 'Croupe', 'Rein', 'Fesse', 'Flanc'],
    'grasset': ['Genou', 'Jarret', 'Hanche', 'Cuisse', 'Jambe'],
    'jarret': ['Genou', 'Grasset', 'Boulet', 'Jambe', 'Canon'],
    'genou': ['Jarret', 'Coude', 'Boulet', 'Grasset', 'Canon'],
    'coude': ['Genou', 'Épaule', 'Avant-bras', 'Passage de sangle', 'Grasset'],
    'boulet_anterieur': ['Paturon', 'Couronne', 'Genou', 'Canon', 'Jarret'],
    'paturon_anterieur': ['Boulet', 'Couronne', 'Canon', 'Sabot', 'Talon'],
    'canon_anterieur': ['Avant-bras', 'Paturon', 'Jambe', 'Boulet', 'Genou'],
    'avant_bras': ['Canon', 'Jambe', 'Épaule', 'Coude', 'Genou'],
    'fesse': ['Cuisse', 'Croupe', 'Jambe', 'Hanche', 'Grasset'],
    'cuisse': ['Fesse', 'Jambe', 'Grasset', 'Flanc', 'Hanche'],
    'jambe': ['Cuisse', 'Canon', 'Avant-bras', 'Jarret', 'Fesse'],
    'passage_de_sangle': ['Ventre', 'Poitrail', 'Coude', 'Flanc', 'Garrot'],
}

EXPLICATIONS = {
    'garrot': 'Le garrot est la saillie à la base de l’encolure, entre les épaules : c’est là qu’on mesure la taille du cheval.',
    'croupe': 'La croupe est le dessus de l’arrière-main, entre le rein et la queue.',
    'toupet': 'Le toupet est la mèche de crins qui tombe entre les oreilles sur le front.',
    'poitrail': 'Le poitrail est l’avant de la poitrine, entre les deux antérieurs, sous l’encolure.',
    'ventre': 'Le ventre est le dessous du tronc, entre le passage de sangle et les membres postérieurs.',
    'epaule': 'L’épaule est la grande partie oblique qui part du garrot et descend vers l’avant-bras.',
    'flanc': 'Le flanc est le creux sur le côté, entre les côtes et la hanche : on y observe la respiration.',
    'encolure': 'L’encolure relie la tête au corps ; la crinière pousse sur son bord supérieur.',
    'naseaux': 'Les naseaux sont les narines du cheval, au bout du chanfrein.',
    'criniere': 'La crinière est faite des crins qui poussent sur le bord supérieur de l’encolure.',
    'dos': 'Le dos se trouve entre le garrot et le rein : c’est là que repose la selle.',
    'queue': 'La queue prolonge la colonne vertébrale ; ses crins chassent les insectes.',
    'ganache': 'La ganache est la partie arrondie de la mâchoire inférieure, sous la joue.',
    'chanfrein': 'Le chanfrein est le devant de la tête, du front jusqu’aux naseaux.',
    'nuque': 'La nuque est le haut de la tête, juste derrière les oreilles : la têtière du filet passe dessus.',
    'rein': 'Le rein est la partie du dessus entre le dos et la croupe ; il transmet la poussée des postérieurs.',
    'hanche': 'La pointe de la hanche est l’os saillant à l’avant de la croupe, au-dessus du flanc.',
    'grasset': 'Le grasset est l’articulation à l’avant du postérieur, contre le ventre : il correspond à notre genou.',
    'jarret': 'Le jarret est la grosse articulation du postérieur, au-dessus du canon : il correspond à notre cheville.',
    'genou': 'Le genou est l’articulation de l’antérieur entre l’avant-bras et le canon : il correspond à notre poignet.',
    'coude': 'Le coude est la pointe à l’arrière du haut de l’antérieur, contre le passage de sangle.',
    'boulet_anterieur': 'Le boulet est l’articulation entre le canon et le paturon.',
    'paturon_anterieur': 'Le paturon est la partie entre le boulet et la couronne du sabot.',
    'canon_anterieur': 'Le canon est l’os long et fin entre le genou (ou le jarret) et le boulet.',
    'avant_bras': 'L’avant-bras est la partie musclée de l’antérieur entre le coude et le genou.',
    'fesse': 'La fesse est l’arrière de l’arrière-main, sous la queue.',
    'cuisse': 'La cuisse est la masse musclée sur le côté de l’arrière-main, au-dessus de la jambe.',
    'jambe': 'Chez le cheval, la jambe est la partie du postérieur entre le grasset et le jarret.',
    'passage_de_sangle': 'Le passage de sangle est le creux derrière les coudes, là où passe la sangle.',
    'pince': 'La pince est l’avant du sabot : c’est là que la paroi est la plus épaisse.',
    'quartier': 'Les quartiers sont les côtés du sabot, entre la pince et les talons.',
    'talon': 'Les talons sont à l’arrière du sabot, de part et d’autre de la fourchette.',
    'paroi': 'La paroi est la corne extérieure du sabot, celle qu’on voit pied posé.',
    'ligne_blanche': 'La ligne blanche joint la paroi et la sole : le maréchal y repère où planter les clous.',
    'sole': 'La sole est la corne plus tendre qui couvre le dessous du pied, à l’intérieur de la paroi.',
    'fourchette': 'La fourchette est la partie en V, souple, qui amortit et aide la circulation du sang.',
    'lacune': 'Les lacunes sont les sillons de chaque côté de la fourchette : on les cure avec soin.',
    'pommeau': 'Le pommeau est l’avant relevé de la selle, au-dessus du garrot.',
    'siege': 'Le siège est le creux de la selle où s’assoit le cavalier.',
    'troussequin': 'Le troussequin est l’arrière relevé de la selle.',
    'quartier_selle': 'Le quartier est le grand rabat de cuir où repose la jambe du cavalier.',
    'etrier': 'L’étrier est l’anneau de métal où le cavalier pose le pied.',
    'sangle': 'La sangle passe sous le ventre et tient la selle en place.',
    'tapis': 'Le tapis protège le dos du cheval sous la selle.',
    'tetiere': 'La têtière passe derrière les oreilles, sur la nuque, et tient tout le filet.',
    'frontal': 'Le frontal passe sur le front, devant les oreilles, et empêche la têtière de glisser vers l’arrière.',
    'montant': 'Les montants descendent de chaque côté de la tête et portent le mors.',
    'sous_gorge': 'La sous-gorge passe sous la gorge ; on doit pouvoir y glisser le poing.',
    'muserolle': 'La muserolle fait le tour du nez ; on doit pouvoir y glisser deux doigts.',
    'mors': 'Le mors est la pièce de métal placée dans la bouche, sur les barres.',
    'renes': 'Les rênes relient le mors aux mains du cavalier.',
}

# Jeux de zones pour les questions « Touche … » (repères pas trop proches
# les uns des autres, pour qu'un doigt les distingue).
ZONES_G1 = ['toupet', 'naseaux', 'encolure', 'criniere', 'garrot', 'dos', 'croupe', 'queue',
            'epaule', 'poitrail', 'ventre', 'flanc', 'sabot_anterieur']
ZONES_G3 = ['nuque', 'chanfrein', 'ganache', 'garrot', 'rein', 'croupe', 'hanche', 'fesse', 'cuisse',
            'grasset', 'flanc', 'passage_de_sangle', 'poitrail', 'epaule', 'coude', 'avant_bras', 'genou',
            'canon_anterieur', 'boulet_anterieur', 'jambe', 'jarret', 'canon_posterieur', 'sabot_posterieur']
ZONES_PIED = ['pince', 'quartier', 'talon', 'paroi', 'ligne_blanche', 'sole', 'fourchette', 'lacune']
ZONES_SELLE = ['pommeau', 'siege', 'troussequin', 'quartier_selle', 'etrier', 'sangle', 'tapis']
ZONES_FILET = ['tetiere', 'montant', 'sous_gorge', 'muserolle', 'mors', 'renes']

REPERES_SCHEMA = {'quartier_selle': 'quartier'}


def repere(schema, nom):
    x, y = SCHEMAS[schema]['reperes'][REPERES_SCHEMA.get(nom, nom)]
    return [round(x, 4), round(y, 4)]


def question_zone(id_, galop, domaine, difficulte, schema, cibles, cible, fiche, rayon=0.055, enonce=None):
    regions = SCHEMAS[schema].get('regions', {})
    if all(n in regions for n in cibles):
        # Parties délimitées : le doigt doit tomber dans la partie, et la
        # correction montre la partie entière (pas un rond autour d'un point).
        zones = [{'centre': repere(schema, n), 'polygones': regions[n]} for n in cibles]
    else:
        zones = [repere(schema, n) + [rayon] for n in cibles]
    # Noms des zones (deux canons : on précise le membre pour les distinguer).
    noms = [NOMS[n][1] for n in cibles]
    noms = [NOMS[n][0][3:].capitalize() if noms.count(NOMS[n][1]) > 1 else NOMS[n][1] for n in cibles]
    return {
        'id': id_, 'domaine': domaine, 'type': 'zone',
        'enonce': enonce or f'Touche {NOMS[cible][0]} sur le schéma.',
        'choix': noms,
        'bonne_reponse': [cibles.index(cible)],
        'explication': EXPLICATIONS[cible],
        'difficulte': difficulte,
        'illustration': {'schema': schema},
        'zones': zones,
        'fiche': fiche,
    }


def leurres_repere(cible, autres, n=5):
    bonne = NOMS[cible][1]
    liste = []
    for nom in CONFUSIONS.get(cible, []) + [NOMS[a][1] for a in autres]:
        if nom != bonne and nom not in liste:
            liste.append(nom)
    return liste[:n]


def question_repere(id_, domaine, difficulte, schema, cible, autres, fiche, enonce='Comment s’appelle la partie marquée d’un « ? » ?'):
    return {
        'id': id_, 'domaine': domaine, 'type': 'qcm',
        'enonce': enonce,
        'choix': [NOMS[cible][1]] + leurres_repere(cible, autres),
        'bonne_reponse': [0],
        'explication': EXPLICATIONS[cible],
        'difficulte': difficulte,
        'illustration': {'schema': schema, 'repere': repere(schema, cible)},
        'fiche': fiche,
    }


def qcm_image(id_, domaine, difficulte, schema, enonce, bonne, leurres, explication, fiche):
    return {
        'id': id_, 'domaine': domaine, 'type': 'qcm', 'enonce': enonce,
        'choix': [bonne] + leurres, 'bonne_reponse': [0], 'explication': explication,
        'difficulte': difficulte, 'illustration': {'schema': schema}, 'fiche': fiche,
    }


ROBES = {
    'alezan': ('Alezan', 'Robe alezane : poils et crins de la même couleur, du blond au roux. Pas de crins noirs.'),
    'bai': ('Bai', 'Robe baie : corps marron à roux, crins et bas des membres noirs (les « extrémités noires »).'),
    'noir': ('Noir', 'Robe noire : poils et crins entièrement noirs, sans reflet roux sur le corps.'),
    'gris': ('Gris', 'Robe grise : mélange de poils blancs et noirs ; elle blanchit avec l’âge.'),
    'alezan-brule': ('Alezan brûlé', 'Alezan brûlé : un alezan très foncé, couleur chocolat, crins de la même teinte que le corps.'),
    'bai-brun': ('Bai brun', 'Bai brun : corps presque noir mais plus clair au museau et aux flancs, extrémités noires.'),
    'gris-fonce': ('Gris foncé', 'Gris foncé : beaucoup de poils noirs mêlés aux blancs ; le cheval s’éclaircira en vieillissant.'),
    'isabelle': ('Isabelle', 'Isabelle : corps jaune sable, crins et extrémités noirs, souvent une raie de mulet sur le dos.'),
    'palomino': ('Palomino', 'Palomino : corps doré, crins blancs ou très clairs, sans extrémités noires.'),
    'souris': ('Souris', 'Souris : corps gris cendré uniforme (sans poils blancs mêlés), crins et extrémités noirs, raie de mulet fréquente.'),
    'pie-noir': ('Pie noir', 'Pie noir : grandes plaques blanches et noires bien délimitées.'),
    'pie-alezan': ('Pie alezan', 'Pie alezan : grandes plaques blanches et alezanes, crins alezans ou blancs.'),
    'pie-bai': ('Pie bai', 'Pie bai : plaques blanches sur une robe baie (crins et extrémités noirs hors des plaques blanches).'),
    'rouan': ('Rouan', 'Rouan : poils blancs mêlés à une robe baie, tête et extrémités restant foncées.'),
    'aubere': ('Aubère', 'Aubère : poils blancs mêlés à une robe alezane, tête et bas des membres plus foncés.'),
}
LEURRES_ROBE = {
    'alezan': ['Alezan brûlé', 'Bai', 'Palomino', 'Isabelle', 'Aubère'],
    'bai': ['Alezan', 'Bai brun', 'Alezan brûlé', 'Isabelle', 'Noir'],
    'noir': ['Bai brun', 'Alezan brûlé', 'Gris foncé', 'Souris', 'Bai'],
    'gris': ['Blanc', 'Rouan', 'Souris', 'Aubère', 'Isabelle'],
    'alezan-brule': ['Bai brun', 'Alezan', 'Bai', 'Noir', 'Aubère'],
    'bai-brun': ['Noir', 'Alezan brûlé', 'Bai', 'Souris', 'Gris foncé'],
    'gris-fonce': ['Souris', 'Rouan', 'Noir', 'Gris', 'Aubère'],
    'isabelle': ['Palomino', 'Souris', 'Bai', 'Alezan', 'Café au lait'],
    'palomino': ['Isabelle', 'Alezan', 'Café au lait', 'Crème', 'Aubère'],
    'souris': ['Gris', 'Isabelle', 'Rouan', 'Gris foncé', 'Bai brun'],
    'pie-noir': ['Pie bai', 'Pie alezan', 'Appaloosa', 'Gris', 'Rouan'],
    'pie-alezan': ['Pie bai', 'Pie noir', 'Aubère', 'Alezan', 'Palomino'],
    'pie-bai': ['Pie noir', 'Pie alezan', 'Rouan', 'Bai', 'Isabelle'],
    'rouan': ['Aubère', 'Gris', 'Souris', 'Bai', 'Pie bai'],
    'aubere': ['Rouan', 'Alezan', 'Gris', 'Pie alezan', 'Palomino'],
}

MARQUES = {
    'marque-etoile': ('Une étoile', ['Une liste', 'Une belle face', 'Un ladre', 'Une pelote', 'Un épi'],
                      'Une petite tache blanche sur le front, entre les yeux : c’est une étoile.'),
    'marque-liste': ('Une liste', ['Une belle face', 'Une étoile', 'Un ladre', 'Une balzane', 'Une raie de mulet'],
                     'Une bande blanche étroite qui descend le long du chanfrein : c’est une liste.'),
    'marque-belle-face': ('Une belle face', ['Une liste', 'Une étoile', 'Un ladre', 'Une liste large', 'Un épi'],
                          'Le blanc couvre largement le front et le chanfrein, jusque sur les côtés de la tête : c’est une belle face.'),
    'marque-ladre': ('Du ladre au bout du nez', ['Une liste', 'Une étoile au museau', 'Une balzane', 'Du blanc de pelage', 'Une pelote au nez'],
                     'Le ladre est une peau rose, sans pigment, autour des naseaux ou de la bouche.'),
    'marque-principe': ('Un principe de balzane', ['Une balzane', 'Une balzane haut-chaussée', 'Une liste', 'Un ladre', 'Une couronne grise'],
                        'Un liseré blanc qui ne dépasse pas la couronne, juste au-dessus du sabot : c’est un principe de balzane.'),
    'marque-balzane': ('Une balzane', ['Un principe de balzane', 'Une balzane haut-chaussée', 'Une balzane chaussée', 'Un ladre', 'Une liste'],
                       'Le blanc monte au-dessus de la couronne mais reste sous le milieu du canon : c’est une balzane.'),
    'marque-haut-chaussee': ('Une balzane haut-chaussée', ['Une balzane', 'Un principe de balzane', 'Une balzane simple', 'Une belle face', 'Une liste'],
                             'Le blanc dépasse le milieu du canon et monte jusqu’au jarret : la balzane est haut-chaussée.'),
}

OBSTACLES = {
    'obstacle-croix': ('Une croix', 'Deux barres croisées : le centre, plus bas, guide le cheval au milieu de l’obstacle.'),
    'obstacle-vertical': ('Un vertical', 'Des barres l’une au-dessus de l’autre, dans un même plan : obstacle droit, sans largeur.'),
    'obstacle-oxer-montant': ('Un oxer montant', 'Deux plans de barres, le second plus haut que le premier : l’oxer montant est facile à juger pour le cheval.'),
    'obstacle-oxer-carre': ('Un oxer carré', 'Deux plans de barres à la même hauteur : l’oxer carré demande plus d’impulsion.'),
    'obstacle-triple-barre': ('Une triple barre', 'Trois plans de barres de plus en plus hauts : c’est l’obstacle le plus large.'),
}
NOMS_OBSTACLES = ['Une croix', 'Un vertical', 'Un oxer montant', 'Un oxer carré', 'Une triple barre', 'Un mur', 'Une rivière']

APLOMBS = {
    'aplomb-profil-regulier': ('Régulier', ['Campé du devant', 'Sous lui du devant', 'Panard', 'Arqué', 'Brassicourt'],
                               'De profil, la verticale tombant du milieu de l’avant-bras partage le genou, le canon et le boulet et touche le sol juste derrière les talons : l’aplomb est régulier.'),
    'aplomb-profil-campe': ('Campé du devant', ['Sous lui du devant', 'Régulier', 'Arqué', 'Brassicourt', 'Cagneux'],
                            'Le membre part vers l’avant par rapport à la verticale : le cheval est campé du devant.'),
    'aplomb-profil-sous-lui': ('Sous lui du devant', ['Campé du devant', 'Régulier', 'Brassicourt', 'Panard', 'Arqué'],
                               'Le membre part vers l’arrière, sous le corps : le cheval est sous lui du devant.'),
    'aplomb-face-regulier': ('Régulier', ['Panard', 'Cagneux', 'Serré du devant', 'Ouvert du devant', 'Campé du devant'],
                             'De face, la verticale partage le membre en deux et la pince pointe droit devant : l’aplomb est régulier.'),
    'aplomb-face-panard': ('Panard', ['Cagneux', 'Régulier', 'Serré du devant', 'Ouvert du devant', 'Sous lui du devant'],
                           'La pince tourne vers l’extérieur : le cheval est panard. Le cagneux, lui, a la pince tournée vers l’intérieur.'),
    'aplomb-face-cagneux': ('Cagneux', ['Panard', 'Régulier', 'Ouvert du devant', 'Serré du devant', 'Campé du devant'],
                            'La pince tourne vers l’intérieur : le cheval est cagneux. Le panard, lui, a la pince tournée vers l’extérieur.'),
}


def generer():
    par_galop = {n: [] for n in range(1, 8)}
    cc = 'connaissance_cheval'

    # Galop 1 : premières parties du corps, robes de base.
    for cible in ['garrot', 'croupe', 'encolure', 'poitrail', 'flanc', 'naseaux', 'criniere', 'dos', 'epaule', 'ventre']:
        par_galop[1].append(question_zone(f'g1-sch-zone-{cible}', 1, cc, 1, 'cheval', ZONES_G1, cible, 'g1-fiche-corps'))
    for cible in ['garrot', 'croupe', 'toupet', 'poitrail', 'ventre', 'epaule', 'flanc']:
        par_galop[1].append(question_repere(f'g1-sch-nom-{cible}', cc, 2, 'cheval', cible,
                                            [z for z in ZONES_G1 if z != cible], 'g1-fiche-corps'))
    for robe in ['alezan', 'bai', 'noir', 'gris']:
        nom, expl = ROBES[robe]
        par_galop[1].append(qcm_image(f'g1-sch-robe-{robe}', cc, 1 if robe != 'gris' else 2, f'robe-{robe}',
                                      'Quelle est la robe de ce cheval ?', nom, LEURRES_ROBE[robe], expl, 'g1-fiche-robes'))

    # Photos sous licence libre (assets/photos/, crédits affichés dans l'app).
    photos = json.loads((RACINE / 'assets' / 'photos' / 'credits.json').read_text(encoding='utf-8')) \
        if (RACINE / 'assets' / 'photos' / 'credits.json').exists() else {}
    for robe, niveau in [('alezan', 1), ('bai', 1), ('noir', 1), ('gris', 1), ('isabelle', 2), ('palomino', 2), ('pie-alezan', 2)]:
        if f'photo-robe-{robe}' not in photos:
            continue
        nom, expl = ROBES[robe]
        par_galop[niveau].append(qcm_image(f'g{niveau}-sch-photo-{robe}', cc, 2, f'photo-robe-{robe}',
                                           'D’après cette photo, quelle est la robe de ce cheval ?', nom, LEURRES_ROBE[robe], expl,
                                           'g1-fiche-robes' if niveau == 1 else 'g2-fiche-robes'))

    # Galop 2 : robes, marques, filet et selle.
    for robe in ['alezan-brule', 'bai-brun', 'gris-fonce', 'isabelle', 'palomino', 'souris', 'pie-noir', 'pie-alezan', 'pie-bai']:
        nom, expl = ROBES[robe]
        par_galop[2].append(qcm_image(f'g2-sch-robe-{robe}', cc, 2, f'robe-{robe}',
                                      'Quelle est la robe de ce cheval ?', nom, LEURRES_ROBE[robe], expl, 'g2-fiche-robes'))
    for schema, (bonne, leurres, expl) in MARQUES.items():
        par_galop[2].append(qcm_image(f'g2-sch-{schema}', cc, 2, schema,
                                      'Quelle marque blanche porte ce cheval ?', bonne, leurres, expl, 'g2-fiche-marques'))
    for cible in ZONES_FILET:
        par_galop[2].append(question_zone(f'g2-sch-zone-filet-{cible.replace("_", "-")}', 2, 'soins_cheval', 2, 'filet',
                                          ZONES_FILET, cible, 'g2-fiche-filet', rayon=0.06))
    for cible in ['frontal', 'sous_gorge', 'muserolle', 'montant']:
        par_galop[2].append(question_repere(f'g2-sch-nom-filet-{cible.replace("_", "-")}', 'soins_cheval', 2, 'filet', cible,
                                            ['tetiere', 'frontal', 'montant', 'sous_gorge', 'muserolle', 'mors', 'renes'] + ['quartier_selle'],
                                            'g2-fiche-filet', enonce='Sur ce filet, comment s’appelle la pièce marquée d’un « ? » ?'))
    for cible in ZONES_SELLE:
        par_galop[2].append(question_zone(f'g2-sch-zone-selle-{cible.replace("_", "-")}', 2, 'soins_cheval', 2, 'selle',
                                          ZONES_SELLE, cible, 'g2-fiche-selle', rayon=0.07))
    for cible in ['pommeau', 'troussequin', 'quartier_selle', 'siege']:
        par_galop[2].append(question_repere(f'g2-sch-nom-selle-{cible.replace("_", "-")}', 'soins_cheval', 2, 'selle', cible,
                                            ZONES_SELLE + ['etriviere', 'frontal'], 'g2-fiche-selle',
                                            enonce='Sur cette selle, comment s’appelle la partie marquée d’un « ? » ?'))

    # Galop 3 : extérieur détaillé, pied, obstacles.
    fiche_zone = lambda c: 'g3-fiche-avant-main' if c in {'nuque', 'chanfrein', 'ganache', 'garrot', 'poitrail', 'epaule', 'coude', 'avant_bras', 'genou', 'canon_anterieur', 'boulet_anterieur', 'passage_de_sangle'} else 'g3-fiche-arriere-main'
    for cible in ['ganache', 'nuque', 'chanfrein', 'coude', 'genou', 'boulet_anterieur', 'canon_anterieur', 'avant_bras',
                  'rein', 'hanche', 'grasset', 'jarret', 'jambe', 'fesse', 'passage_de_sangle']:
        par_galop[3].append(question_zone(f'g3-sch-zone-{cible.replace("_", "-")}', 3, cc, 3, 'cheval', ZONES_G3, cible,
                                          fiche_zone(cible), rayon=0.045))
    for cible in ['ganache', 'chanfrein', 'grasset', 'jarret', 'genou', 'coude', 'rein', 'hanche', 'paturon_anterieur', 'avant_bras', 'cuisse', 'jambe']:
        par_galop[3].append(question_repere(f'g3-sch-nom-{cible.replace("_", "-")}', cc, 3, 'cheval', cible,
                                            [z for z in ZONES_G3 if z != cible], fiche_zone(cible)))
    for cible in ZONES_PIED:
        par_galop[3].append(question_zone(f'g3-sch-zone-pied-{cible.replace("_", "-")}', 3, 'soins_cheval', 3, 'pied-dessous',
                                          ZONES_PIED, cible, 'g3-fiche-pied', rayon=0.07,
                                          enonce=f'Pied vu de dessous : touche {NOMS[cible][0]}.'))
    for cible in ['fourchette', 'sole', 'ligne_blanche', 'lacune', 'talon']:
        autres = [z for z in ZONES_PIED if z != cible] + ['Couronne', 'Périople']
        q = question_repere(f'g3-sch-nom-pied-{cible.replace("_", "-")}', 'soins_cheval', 3, 'pied-dessous', cible, [], 'g3-fiche-pied',
                            enonce='Pied vu de dessous : comment s’appelle la partie marquée d’un « ? » ?')
        q['choix'] = [NOMS[cible][1]] + [NOMS[a][1] if a in NOMS else a for a in autres if a != cible][:5]
        par_galop[3].append(q)
    for schema, (bonne, expl) in OBSTACLES.items():
        par_galop[3].append(qcm_image(f'g3-sch-{schema}', 'pratique_a_cheval', 2, schema,
                                      'Quel est cet obstacle (vu de profil, le cheval arrive par la gauche) ?', bonne,
                                      [n for n in NOMS_OBSTACLES if n != bonne][:5], expl, 'g3-fiche-obstacles'))

    # Galop 4 : signalement (robes mélangées, balzanes).
    for robe in ['rouan', 'aubere']:
        nom, expl = ROBES[robe]
        par_galop[4].append(qcm_image(f'g4-sch-robe-{robe}', cc, 3, f'robe-{robe}',
                                      'Pour le signalement, quelle est la robe de ce cheval ?', nom, LEURRES_ROBE[robe], expl, 'g4-fiche-signalement'))
    par_galop[4].append(qcm_image(
        'g4-sch-signalement-pd', cc, 3, 'marque-balzane-pd',
        'Ce cheval est vu de son côté gauche. Quel membre porte la balzane ?',
        'Le postérieur droit', ['Le postérieur gauche', 'L’antérieur droit', 'L’antérieur gauche', 'Les deux postérieurs', 'Aucun : c’est un principe'],
        'Le membre blanc est le postérieur le plus éloigné : vu du côté gauche, c’est le postérieur droit. On le signale « balzane postérieur droit ».',
        'g4-fiche-signalement'))
    par_galop[4].append(qcm_image(
        'g4-sch-signalement-quatre', cc, 3, 'marque-quatre',
        'Quelles marques porte ce cheval alezan brûlé ?',
        'Liste, quatre balzanes dont une haut-chaussée', ['Belle face, quatre balzanes dont deux haut-chaussées', 'Liste, trois balzanes et un principe de balzane',
                                                          'Étoile, quatre balzanes toutes haut-chaussées', 'Liste, deux balzanes et deux principes',
                                                          'Belle face, quatre balzanes chaussées'],
        'Une bande étroite sur le chanfrein (liste) et du blanc aux quatre membres ; au postérieur gauche, il monte au-dessus du milieu du canon : balzane haut-chaussée.',
        'g4-fiche-signalement'))

    # Galop 7 : aplombs.
    for schema, (bonne, leurres, expl) in APLOMBS.items():
        vue = 'de profil' if 'profil' in schema else 'de face'
        par_galop[7].append(qcm_image(f'g7-sch-{schema}', cc, 3, schema,
                                      f'Cet antérieur est vu {vue}. Comment est son aplomb ?', bonne, leurres, expl, 'g7-fiche-defauts'))
    return par_galop


def questions_v12():
    """Parcours vus de dessus, mors, ordres sur schéma."""
    q = {n: [] for n in range(1, 8)}
    cc, pac = 'connaissance_cheval', 'pratique_a_cheval'

    # Parcours 1 (Galop 4)
    p1 = 'g4-fiche-parcours'
    q[4].append({
        'id': 'g4-sch-parcours-arrivee', 'domaine': pac, 'type': 'zone', 'difficulte': 2,
        'enonce': 'Sur ce parcours, touche la ligne d’arrivée.',
        'choix': ['Ligne de départ', 'Ligne d’arrivée'], 'bonne_reponse': [1],
        'explication': 'La ligne d’arrivée se franchit après le dernier obstacle (ici le 7) ; la ligne de départ, avant le 1. '
                       'Toutes deux sont marquées par un drapeau rouge et un drapeau blanc.',
        'illustration': {'schema': 'parcours-1'},
        'zones': [repere('parcours-1', 'depart') + [0.09], repere('parcours-1', 'arrivee') + [0.09]], 'fiche': p1,
    })
    q[4].append(qcm_image('g4-sch-parcours-efforts', pac, 3, 'parcours-1',
                          'Combien d’efforts (sauts) compte ce parcours ?', '8',
                          ['7', '9', '6', '10', '5'],
                          'Il y a 7 numéros, mais le 5 est un double (5a et 5b) : chaque élément d’une combinaison compte comme un effort. 6 + 2 = 8.', p1))
    q[4].append(qcm_image('g4-sch-parcours-sens-6', pac, 3, 'parcours-1',
                          'Dans quel sens se saute l’obstacle 6 ?', 'Vers le haut et la droite du schéma',
                          ['Vers le bas et la gauche du schéma', 'Vers le haut et la gauche du schéma',
                           'Vers le bas et la droite du schéma', 'Dans un sens ou dans l’autre, au choix', 'Vers la gauche du schéma'],
                          'Le drapeau rouge est toujours à droite du cavalier, le blanc à gauche. Au 6, le rouge est en bas à droite : '
                          'on saute donc vers le haut et la droite.', p1))
    q[4].append(qcm_image('g4-sch-parcours-triple-barre', pac, 2, 'parcours-1',
                          'Sur ce parcours, quel obstacle est une triple barre ?', 'Le 7',
                          ['Le 2', 'Le 4', 'Le 5b', 'Le 3', 'Le 6'],
                          'Vu de dessus, chaque trait est un plan de barres : le 7 en a trois (triple barre). Le 2, le 4 et le 5b en ont deux : ce sont des oxers.', p1))
    q[4].append(qcm_image('g4-sch-parcours-drapeau', pac, 2, 'parcours-1-legende',
                          'En abordant un obstacle, où doit se trouver le drapeau rouge ?', 'À ta droite',
                          ['À ta gauche', 'Devant toi, au milieu', 'Sur le plan de barres le plus haut', 'Côté sortie de piste', 'Côté juges'],
                          'Rouge à droite, blanc à gauche : c’est ainsi qu’on sait dans quel sens sauter un obstacle, et quand on passe les lignes de départ et d’arrivée.', p1))

    # Parcours 2 (Galop 6)
    p2 = 'g6-fiche-combinaisons'
    q[6].append(qcm_image('g6-sch-parcours-efforts', pac, 3, 'parcours-2',
                          'Combien d’efforts compte ce parcours ?', '12',
                          ['9', '10', '11', '13', '14'],
                          '9 numéros, dont un triple (4a, 4b, 4c) et un double (8a, 8b) : 7 + 3 + 2 = 12 efforts.', p2))
    q[6].append(qcm_image('g6-sch-parcours-refus-4b', pac, 3, 'parcours-2',
                          'Ton cheval refuse au 4b. Que ressautes-tu ?', 'Toute la combinaison, depuis le 4a',
                          ['Seulement le 4b, là où il a refusé', 'Le 4b puis le 4c, sans le 4a', 'Rien : on continue au 5 directement', 'Le 4c seulement, pour finir le triple', 'Le 3, puis toute la combinaison'],
                          'Après un refus dans une combinaison, on reprend la combinaison entière : 4a, 4b, 4c.', p2))
    q[6].append(qcm_image('g6-sch-parcours-sens-5', pac, 2, 'parcours-2',
                          'Dans quel sens se saute l’obstacle 5 ?', 'Vers le bas du schéma',
                          ['Vers le haut du schéma', 'Vers la gauche du schéma', 'Vers la droite du schéma', 'Dans un sens ou dans l’autre', 'En diagonale vers le haut'],
                          'Au 5, le drapeau rouge est à gauche du schéma. Un cavalier qui va vers le bas du schéma a sa droite du côté gauche du schéma : il voit bien le rouge à droite.', p2))
    q[6].append({
        'id': 'g6-sch-parcours-depart', 'domaine': pac, 'type': 'zone', 'difficulte': 2,
        'enonce': 'Sur ce parcours, touche la ligne de départ.',
        'choix': ['Ligne de départ', 'Ligne d’arrivée'], 'bonne_reponse': [0],
        'explication': 'Le départ se trouve avant le 1 (en bas à droite) ; l’arrivée, après le dernier obstacle (le 9).',
        'illustration': {'schema': 'parcours-2'},
        'zones': [repere('parcours-2', 'depart') + [0.09], repere('parcours-2', 'arrivee') + [0.09]], 'fiche': p2,
    })

    # Mors
    noms_mors = ['Filet à simple brisure', 'Filet à double brisure', 'Filet à aiguilles', 'Mors Baucher', 'Pelham', 'Mors de bride']
    infos = {
        'mors-filet-simple': (0, 5, 'g5-fiche-mors', 'Deux anneaux libres et un canon brisé en son milieu : le filet le plus courant, sans effet de levier.'),
        'mors-filet-double': (1, 5, 'g5-fiche-mors', 'Le canon est brisé deux fois, avec une petite pièce au centre : il épouse mieux la langue et pince moins.'),
        'mors-filet-aiguilles': (2, 5, 'g5-fiche-mors', 'Les aiguilles de chaque côté empêchent le mors de glisser dans la bouche et aident à tourner : utile pour les jeunes chevaux.'),
        'mors-baucher': (3, 5, 'g5-fiche-mors', 'Le Baucher a un petit anneau au-dessus du canon pour le montant : le mors est stable dans la bouche.'),
        'mors-pelham': (4, 6, 'g6-fiche-enrenements', 'Le pelham a des branches, une gourmette et deux paires d’anneaux : rênes de filet en haut, rênes de bride en bas, sur un seul canon.'),
        'mors-bride': (5, 7, 'g7-fiche-bride', 'Branches, gourmette et liberté de langue au milieu du canon : c’est le mors de bride, utilisé avec un filet de bride.'),
    }
    for schema, (i, niveau, fiche, expl) in infos.items():
        leurres = [n for n in noms_mors if n != noms_mors[i]][:4] + ['Hackamore']
        q[niveau].append(qcm_image(f'g{niveau}-sch-{schema}', 'soins_cheval', 3 if niveau > 5 else 2, schema,
                                   'Quel est ce mors ?', noms_mors[i], leurres, expl, fiche))

    # Photos : race, obstacle
    photos = json.loads((RACINE / 'assets' / 'photos' / 'credits.json').read_text(encoding='utf-8'))
    if 'photo-cso-vertical' in photos:
        q[3].append(qcm_image('g3-sch-photo-vertical', pac, 2, 'photo-cso-vertical',
                              'D’après cette photo, quel type d’obstacle le cheval saute-t-il ?', 'Un vertical',
                              ['Un oxer carré', 'Une triple barre', 'Une croix', 'Un oxer montant', 'Une rivière'],
                              'Les barres sont les unes au-dessus des autres, dans un seul plan : c’est un vertical, sans largeur.',
                              'g3-fiche-obstacles'))
    if 'photo-cross' in photos:
        q[6].append(qcm_image('g6-sch-photo-cross', pac, 2, 'photo-cross',
                              'Sur cette photo, dans quelle discipline le couple est-il engagé ?', 'Le cross (concours complet)',
                              ['Le saut d’obstacles en carrière', 'Le dressage', 'L’endurance', 'Le TREC, en maîtrise des allures', 'Le hunter'],
                              'Obstacle fixe en bois, terrain naturel en extérieur : c’est un parcours de cross, l’une des trois épreuves du concours complet.',
                              'g6-fiche-cross'))

    # Ordres sur schéma
    def ordre(id_, niveau, domaine, schema, enonce, etapes, expl, fiche, difficulte=2):
        q[niveau].append({'id': id_, 'domaine': domaine, 'type': 'ordre', 'enonce': enonce, 'choix': etapes,
                          'explication': expl, 'difficulte': difficulte, 'illustration': {'schema': schema}, 'fiche': fiche})

    ordre('g1-sch-ordre-dessus', 1, cc, 'cheval', 'Remets dans l’ordre, de la tête vers la queue, le dessus du cheval.',
          ['Toupet', 'Encolure', 'Garrot', 'Dos', 'Croupe', 'Queue'],
          'Du toupet entre les oreilles, on suit l’encolure jusqu’au garrot, puis le dos (sous la selle), la croupe et la queue.', 'g1-fiche-corps', 1)
    ordre('g3-sch-ordre-anterieur', 3, cc, 'cheval', 'Remets dans l’ordre, de haut en bas, les parties de l’antérieur.',
          ['Épaule', 'Avant-bras', 'Genou', 'Canon', 'Boulet', 'Paturon'],
          'Sous l’épaule, l’avant-bras descend jusqu’au genou ; puis le canon, le boulet, le paturon et le sabot.', 'g3-fiche-avant-main', 3)
    ordre('g3-sch-ordre-posterieur', 3, cc, 'cheval', 'Remets dans l’ordre, de haut en bas, les parties du postérieur.',
          ['Hanche', 'Cuisse', 'Jambe', 'Jarret', 'Canon', 'Boulet'],
          'Sous la hanche, la cuisse puis la jambe mènent au jarret ; plus bas, le canon et le boulet, comme à l’antérieur.', 'g3-fiche-arriere-main', 3)
    ordre('g3-sch-ordre-dessus', 3, cc, 'cheval', 'Remets dans l’ordre, de la tête vers la queue, le dessus du cheval.',
          ['Nuque', 'Encolure', 'Garrot', 'Dos', 'Rein', 'Croupe'],
          'Le rein, partie la plus fragile du dessus, se trouve entre le dos et la croupe.', 'g3-fiche-arriere-main', 2)
    ordre('g2-sch-ordre-filet', 2, 'soins_cheval', 'filet', 'Remets dans l’ordre, de haut en bas, les pièces du filet.',
          ['Têtière', 'Frontal', 'Muserolle', 'Mors'],
          'La têtière passe sur la nuque, le frontal sur le front ; la muserolle entoure le nez au-dessus du mors.', 'g2-fiche-filet', 2)
    ordre('g3-sch-ordre-pied', 3, 'soins_cheval', 'pied-dessous', 'Pied vu de dessous : remets dans l’ordre, de l’extérieur vers le centre.',
          ['Paroi', 'Ligne blanche', 'Sole', 'Fourchette'],
          'La paroi entoure le pied ; la ligne blanche la joint à la sole ; la fourchette est au centre, vers les talons.', 'g3-fiche-pied', 3)
    return q


def main():
    random.seed(7)
    total = 0
    supplement = questions_v12()
    for niveau, questions in generer().items():
        questions = questions + supplement[niveau]
        chemin = CONTENU / f'galop{niveau}.json'
        donnees = json.loads(chemin.read_text(encoding='utf-8'))
        ids_fiches = {f['id'] for f in donnees['fiches']}
        gardees = [q for q in donnees['questions'] if '-sch-' not in q['id']]
        for q in questions:
            assert q['fiche'] in ids_fiches, (q['id'], q['fiche'])
            assert q['illustration']['schema'] in SCHEMAS or q['illustration']['schema'].startswith('photo-'), q['id']
            assert len(set(q['choix'])) == len(q['choix']), (q['id'], q['choix'])
            if q['type'] == 'qcm':
                assert len(q['choix']) >= 6, q['id']
            if q['type'] == 'ordre':
                assert 'bonne_reponse' not in q and len(q['choix']) >= 3, q['id']
        donnees['questions'] = gardees + questions
        chemin.write_text(json.dumps(donnees, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        total += len(questions)
        print(f'galop{niveau}.json : {len(questions)} questions illustrées')
    print(f'{total} questions illustrées au total')


def ecrire_cartes():
    """Cartes de révision « parties » (assets/contenu/cartes_parties.json) :
    un repère sur un schéma au recto, son nom et son explication au verso."""
    jeux = [
        ('cheval', ZONES_G1, 1, 'g1-fiche-corps'),
        ('cheval', [z for z in ZONES_G3 if z not in ZONES_G1] + ['paturon_anterieur'], 3, None),
        ('pied-dessous', ZONES_PIED, 3, 'g3-fiche-pied'),
        ('selle', ZONES_SELLE + ['etriviere'], 2, 'g2-fiche-selle'),
        ('filet', ZONES_FILET + ['frontal'], 2, 'g2-fiche-filet'),
    ]
    cartes = []
    for schema, noms, galop, fiche in jeux:
        for nom in noms:
            if nom not in EXPLICATIONS:
                continue
            x, y = repere(schema, nom)
            avant = {'nuque', 'chanfrein', 'ganache', 'garrot', 'poitrail', 'epaule', 'coude', 'avant_bras', 'genou',
                     'canon_anterieur', 'boulet_anterieur', 'paturon_anterieur', 'passage_de_sangle'}
            cartes.append({
                'id': f'part:{schema}:{nom}',
                'recto': 'Comment s’appelle la partie marquée ?',
                'verso': NOMS[nom][1] if nom not in ('canon_anterieur', 'boulet_anterieur', 'canon_posterieur')
                else NOMS[nom][0][3:].capitalize(),
                'explication': EXPLICATIONS[nom],
                'galop': galop,
                'schema': schema,
                'repere': [x, y],
                'fiche': fiche or ('g3-fiche-avant-main' if nom in avant else 'g3-fiche-arriere-main'),
            })
    (CONTENU / 'cartes_parties.json').write_text(json.dumps({'cartes': cartes}, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{len(cartes)} cartes « parties »')


if __name__ == '__main__':
    main()
    ecrire_cartes()
