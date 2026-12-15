#!/usr/bin/env python3
"""Écrit assets/contenu/lexique.json (lexique de l'app et page lexique.html
du site). Chaque mot : (mot, Galop où il apparaît, fiche liée ou None,
définition). Les fiches liées sont vérifiées.

    python3 outils/contenu/lexique.py
"""
import json
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
CONTENU = RACINE / 'assets' / 'contenu'

MOTS = [
    # Galop 1
    ('Alezan', 1, 'g1-fiche-robes', "Robe dont le corps et les crins sont de la même couleur, du blond au roux foncé, sans crins noirs."),
    ('Allure', 1, 'g1-fiche-allures', "Façon de se déplacer du cheval. Les trois allures naturelles : le pas (4 temps), le trot (2 temps) et le galop (3 temps)."),
    ('Antérieur', 1, 'g1-fiche-corps', "Membre de devant du cheval. Les membres de derrière sont les postérieurs."),
    ('Bai', 1, 'g1-fiche-robes', "Robe au corps brun-roux avec les crins et le bas des membres noirs."),
    ('Bombe', 1, 'g1-fiche-tenue', "Casque d'équitation, obligatoire pour monter. On le remplace après une chute violente, même s'il paraît intact."),
    ('Bouchon', 1, 'g1-fiche-pansage', "Brosse à poils durs qui enlève la poussière décollée par l'étrille."),
    ('Box', 1, 'g1-fiche-box-pre', "Stalle fermée où le cheval vit à l'écurie, sur une litière."),
    ('Carrière', 1, 'g1-fiche-carriere', "Terrain de travail extérieur, clos, de 20 × 40 m ou 20 × 60 m, repéré par des lettres."),
    ('Crinière', 1, 'g1-fiche-corps', "Crins qui poussent sur le bord supérieur de l'encolure."),
    ('Cure-pied', 1, 'g1-fiche-pansage', "Crochet qui sert à nettoyer le dessous des pieds, du talon vers la pince."),
    ('Croupe', 1, 'g1-fiche-corps', "Dessus de l'arrière-main, entre le rein et la queue."),
    ('Doubler', 1, 'g1-fiche-vocabulaire', "Quitter la piste pour traverser la carrière en ligne droite, dans la largeur ou dans la longueur."),
    ('Encolure', 1, 'g1-fiche-corps', "Partie du cheval entre la tête et le garrot ; la crinière pousse sur son bord supérieur."),
    ('Étrier', 1, 'g1-fiche-harnachement', "Anneau de métal suspendu à l'étrivière, où le cavalier pose le pied."),
    ('Étrille', 1, 'g1-fiche-pansage', "Outil à picots, en caoutchouc ou en métal, passé en petits cercles pour décoller la saleté. Jamais sur la tête ni sur les os."),
    ('Filet', 1, 'g1-fiche-harnachement', "Partie du harnachement qui se place sur la tête et porte le mors ; on dit aussi bride à filet."),
    ('Garrot', 1, 'g1-fiche-corps', "Saillie à la jonction de l'encolure et du dos ; on mesure la taille du cheval au garrot."),
    ('Gris', 1, 'g1-fiche-robes', "Robe faite d'un mélange de poils blancs et noirs, qui blanchit avec l'âge."),
    ('Licol', 1, 'g1-fiche-licol', "Harnachement de tête sans mors, pour mener et attacher le cheval."),
    ('Longe', 1, 'g1-fiche-licol', "Corde qui s'accroche au licol pour mener ou attacher le cheval."),
    ('Main (à gauche, à droite)', 1, 'g1-fiche-vocabulaire', "On est à main gauche quand l'intérieur de la carrière est à gauche du cavalier, à main droite quand il est à droite."),
    ('Mors', 1, 'g1-fiche-harnachement', "Pièce de métal placée dans la bouche du cheval, sur les barres, reliée aux rênes."),
    ('Naseaux', 1, 'g1-fiche-corps', "Narines du cheval."),
    ('Noir', 1, 'g1-fiche-robes', "Robe aux poils et aux crins entièrement noirs, sans reflet roux."),
    ('Nœud d’attache', 1, 'g1-fiche-licol', "Nœud qui se défait d'un coup en tirant sur le bout libre : on attache toujours le cheval avec lui."),
    ('Pansage', 1, 'g1-fiche-pansage', "Toilette du cheval avant et après le travail : étrille, bouchon, brosse douce, cure-pied."),
    ('Pas', 1, 'g1-fiche-allures', "Allure marchée à 4 temps : les membres se posent l'un après l'autre."),
    ('Piste', 1, 'g1-fiche-vocabulaire', "Chemin qui longe les côtés de la carrière, au plus près de la lice."),
    ('Poney', 1, 'g1-fiche-poney-cheval', "Équidé qui mesure 1,48 m au plus au garrot (non ferré)."),
    ('Postérieur', 1, 'g1-fiche-corps', "Membre de derrière du cheval."),
    ('Rênes', 1, 'g1-fiche-aides', "Lanières de cuir qui relient le mors aux mains du cavalier."),
    ('Robe', 1, 'g1-fiche-robes', "Ensemble des couleurs de la peau, des poils et des crins du cheval."),
    ('Sangle', 1, 'g1-fiche-harnachement', "Large courroie qui passe sous le ventre et tient la selle ; on la resserre avant de monter."),
    ('Selle', 1, 'g1-fiche-harnachement', "Siège de cuir posé sur le dos du cheval, sur un tapis."),
    ('Toupet', 1, 'g1-fiche-corps', "Mèche de crins qui tombe entre les oreilles sur le front."),
    ('Transition', 1, 'g1-fiche-allures', "Passage d'une allure à une autre : montante (pas → trot) ou descendante (trot → pas)."),
    ('Trot', 1, 'g1-fiche-allures', "Allure sautée à 2 temps : les membres se posent par paires en diagonale (diagonaux)."),
    ('Galop (allure)', 1, 'g1-fiche-allures', "Allure sautée à 3 temps, suivie d'un temps de suspension."),
    # Galop 2
    ('Balzane', 2, 'g2-fiche-marques', "Marque blanche au bas d'un membre, au-dessus de la couronne. Haut-chaussée si elle dépasse le milieu du canon."),
    ('Belle face', 2, 'g2-fiche-marques', "Large marque blanche qui couvre le front et le chanfrein."),
    ('Diagonal', 2, 'g2-fiche-trot-enleve', "Au trot, paire formée d'un antérieur et du postérieur opposé. Au trot enlevé, on change de diagonal en changeant de main."),
    ('Étoile', 2, 'g2-fiche-marques', "Petite marque blanche sur le front."),
    ('Étrivière', 2, 'g2-fiche-selle', "Courroie réglable qui relie l'étrier à la selle."),
    ('Frontal', 2, 'g2-fiche-filet', "Pièce du filet qui passe sur le front, devant les oreilles."),
    ('Isabelle', 2, 'g2-fiche-robes', "Robe au corps jaune sable, crins et extrémités noirs, souvent avec une raie de mulet."),
    ('Ladre', 2, 'g2-fiche-marques', "Peau rose, sans pigment, souvent autour des naseaux ou des yeux."),
    ('Liste', 2, 'g2-fiche-marques', "Bande blanche étroite qui descend le long du chanfrein."),
    ('Montant', 2, 'g2-fiche-filet', "Pièce du filet qui descend le long de la joue et porte le mors."),
    ('Muserolle', 2, 'g2-fiche-filet', "Pièce du filet qui fait le tour du nez ; on doit pouvoir y glisser deux doigts."),
    ('Palomino', 2, 'g2-fiche-robes', "Robe au corps doré avec des crins blancs ou très clairs."),
    ('Pie', 2, 'g2-fiche-robes', "Robe à grandes plaques blanches sur une autre couleur : pie noir, pie alezan, pie bai."),
    ('Pommeau', 2, 'g2-fiche-selle', "Avant relevé de la selle, au-dessus du garrot."),
    ('Sous-gorge', 2, 'g2-fiche-filet', "Pièce du filet qui passe sous la gorge ; on doit pouvoir y glisser le poing."),
    ('Têtière', 2, 'g2-fiche-filet', "Pièce du filet qui passe sur la nuque, derrière les oreilles."),
    ('Troussequin', 2, 'g2-fiche-selle', "Arrière relevé de la selle."),
    ('Quartier (de selle)', 2, 'g2-fiche-selle', "Grand rabat de cuir de la selle sur lequel repose la jambe du cavalier."),
    ('Trot enlevé', 2, 'g2-fiche-trot-enleve', "Le cavalier se lève un temps sur deux, au rythme du trot."),
    ('Grande diagonale', 2, 'g2-fiche-figures-60', "Changement de main d'un coin à l'autre de la carrière en passant par X."),
    ('Demi-volte', 2, 'g2-fiche-changements', "Changement de main : une demi-volte puis une oblique pour revenir sur la piste."),
    ('Ligne du milieu', 2, 'g2-fiche-figures-60', "Ligne qui relie A et C en passant par X."),
    ('X', 2, 'g2-fiche-figures-60', "Centre de la carrière, au croisement de la ligne du milieu et de la ligne E-B."),
    ('Point d’équilibre', 2, 'g2-fiche-obstacle', "Position du cavalier à l'obstacle : fesses légèrement soulevées, buste incliné, talons bas."),
    ('Hiérarchie', 2, 'g2-fiche-troupeau-hierarchie', "Ordre de dominance entre les chevaux d'un troupeau."),
    # Galop 3
    ('Aides', 3, 'g3-fiche-aides', "Moyens d'agir sur le cheval. Naturelles : jambes, mains, assiette, voix. Artificielles : cravache, éperons."),
    ('Avant-main', 3, 'g3-fiche-avant-main', "Partie avant du cheval : tête, encolure, épaules et antérieurs."),
    ('Arrière-main', 3, 'g3-fiche-arriere-main', "Partie arrière du cheval : croupe, hanches et postérieurs."),
    ('Boulet', 3, 'g3-fiche-avant-main', "Articulation entre le canon et le paturon."),
    ('Canon', 3, 'g3-fiche-avant-main', "Os long et fin entre le genou (ou le jarret) et le boulet."),
    ('Chanfrein', 3, 'g3-fiche-avant-main', "Devant de la tête, du front jusqu'aux naseaux."),
    ('Couronne', 3, 'g3-fiche-pied', "Bourrelet au-dessus du sabot, d'où pousse la corne."),
    ('Fourchette', 3, 'g3-fiche-pied', "Partie de corne souple en forme de V sous le pied ; elle amortit et aide la circulation."),
    ('Galop à juste', 3, 'g3-fiche-galop', "Galop sur le bon pied : à main droite, le cheval galope à droite."),
    ('Ganache', 3, 'g3-fiche-avant-main', "Partie arrondie de la mâchoire inférieure, sous la joue."),
    ('Grasset', 3, 'g3-fiche-arriere-main', "Articulation à l'avant du postérieur, contre le ventre ; elle correspond au genou humain."),
    ('Jarret', 3, 'g3-fiche-arriere-main', "Grosse articulation du postérieur, au-dessus du canon ; elle correspond à la cheville humaine."),
    ('Ligne blanche', 3, 'g3-fiche-pied', "Jonction entre la paroi et la sole ; le maréchal y repère où planter les clous."),
    ('Oxer', 3, 'g3-fiche-obstacles', "Obstacle large formé de deux plans de barres, montant ou carré."),
    ('Paroi', 3, 'g3-fiche-pied', "Corne extérieure du sabot."),
    ('Paturon', 3, 'g3-fiche-avant-main', "Partie du membre entre le boulet et la couronne."),
    ('Rêne d’ouverture', 3, 'g3-fiche-renes', "La main s'écarte sur le côté pour emmener le cheval dans cette direction."),
    ('Rêne d’appui', 3, 'g3-fiche-renes', "Rêne qui appuie sur l'encolure, du côté opposé à la direction voulue (on dit aussi rêne contraire)."),
    ('Serpentine', 3, 'g3-fiche-figures', "Figure faite de boucles d'un petit côté à l'autre de la carrière."),
    ('Sole', 3, 'g3-fiche-pied', "Corne plus tendre qui couvre le dessous du pied."),
    ('Vertical', 3, 'g3-fiche-obstacles', "Obstacle droit : barres placées les unes au-dessus des autres dans un même plan."),
    ('Volte', 3, 'g3-fiche-figures', "Petit cercle de 6 à 10 m de diamètre."),
    ('Fourrage', 3, 'g3-fiche-alimentation', "Aliment riche en fibres (foin, herbe, paille) : la base de la ration du cheval."),
    ('Concentré', 3, 'g3-fiche-alimentation', "Aliment riche en énergie (granulés, orge, avoine), donné en petites quantités selon le travail."),
    # Galop 4
    ('Boiterie', 4, 'g4-fiche-boiterie', "Irrégularité de l'allure causée par une douleur ; on l'observe au trot, en main, sur sol dur."),
    ('Coliques', 4, 'g4-fiche-coliques', "Douleurs abdominales du cheval : urgence, on appelle le vétérinaire."),
    ('Ferrure', 4, 'g4-fiche-ferrure', "Pose de fers sous les pieds par le maréchal-ferrant, environ toutes les six à huit semaines."),
    ('Longer', 4, 'g4-fiche-longe', "Faire travailler le cheval en cercle autour de soi, au bout d'une longe."),
    ('Signalement', 4, 'g4-fiche-signalement', "Description qui identifie le cheval : robe, marques, épis, particularités."),
    ('SIRE', 4, 'g4-fiche-identification', "Fichier national d'identification des équidés, géré par l'IFCE."),
    ('Transpondeur', 4, 'g4-fiche-identification', "Puce électronique posée dans l'encolure, qui identifie le cheval."),
    ('Vermifuge', 4, 'g4-fiche-sante', "Traitement contre les vers intestinaux, donné selon un plan établi avec le vétérinaire."),
    ('Rouan', 4, 'g4-fiche-signalement', "Robe où des poils blancs se mêlent à une robe baie, tête et extrémités restant foncées."),
    ('Aubère', 4, 'g4-fiche-signalement', "Robe où des poils blancs se mêlent à une robe alezane."),
    ('TREC', 4, 'g4-fiche-trec', "Techniques de randonnée équestre de compétition : orientation, maîtrise des allures, parcours en terrain varié."),
    # Galop 5
    ('Cession à la jambe', 5, 'g5-fiche-cession', "Le cheval se déplace en avant et de côté, en cédant à une jambe, presque droit."),
    ('Demi-arrêt', 5, 'g5-fiche-demi-arret', "Action brève des aides pour rééquilibrer le cheval ou le préparer à une transition."),
    ('Foulée', 5, 'g5-fiche-distances', "Distance parcourue en un temps de galop, environ 3,50 m pour un cheval en parcours."),
    ('Gymnastique', 5, 'g5-fiche-gymnastique', "Ligne d'obstacles à distances fixes qui fait travailler l'équilibre et la technique du saut."),
    ('Incurvation', 5, 'g5-fiche-incurvation', "Courbure régulière du cheval, de la nuque à la queue, du côté de la courbe."),
    ('Mise en main', 5, 'g5-fiche-contact', "Le cheval cède dans sa mâchoire et sa nuque, en gardant un contact moelleux."),
    ('Rassembler (début)', 5, 'g5-fiche-allures-variations', "Raccourcir l'allure en gardant l'impulsion : le cheval se grandit et engage ses postérieurs."),
    ('Squelette', 5, 'g5-fiche-squelette', "Charpente osseuse du cheval, environ 205 os."),
    # Galop 6
    ('Contre-galop', 6, 'g6-fiche-contre-galop', "Galop volontaire sur le pied extérieur, demandé pour assouplir et équilibrer."),
    ('Enrênement', 6, 'g6-fiche-enrenements', "Équipement (gogue, chambon, rênes allemandes…) qui guide le placer de l'encolure à la longe ou monté."),
    ('Fourbure', 6, 'g6-fiche-fourbure', "Inflammation grave du pied, souvent liée à l'alimentation : urgence vétérinaire."),
    ('Tendinite', 6, 'g6-fiche-tendons', "Inflammation d'un tendon, souvent à l'arrière du canon : chaleur, gonflement, boiterie."),
    ('Combinaison', 6, 'g6-fiche-combinaisons', "Suite de deux ou trois obstacles séparés par une ou deux foulées, notés A, B, C."),
    ('Reculer', 6, 'g6-fiche-reculer', "Le cheval recule droit, par bipèdes diagonaux, sur une demande légère."),
    # Galop 7
    ('Appuyer', 7, 'g7-fiche-appuyer', "Mouvement de deux pistes où le cheval avance de côté, incurvé vers où il va."),
    ('Aplomb', 7, 'g7-fiche-aplombs', "Direction des membres par rapport au sol, vue de face, de profil ou de derrière."),
    ('Bride', 7, 'g7-fiche-bride', "Harnachement à deux mors (mors de bride et filet) et deux paires de rênes."),
    ('Cagneux', 7, 'g7-fiche-defauts', "Défaut d'aplomb : la pince tourne vers l'intérieur."),
    ('Épaule en dedans', 7, 'g7-fiche-epaule-dedans', "Les épaules sont amenées vers l'intérieur, le cheval incurvé autour de la jambe intérieure."),
    ('Gourmette', 7, 'g7-fiche-bride', "Chaînette du mors de bride, placée dans la barbe du cheval."),
    ('Panard', 7, 'g7-fiche-defauts', "Défaut d'aplomb : la pince tourne vers l'extérieur."),
    ('Changement de pied en l’air', 7, 'g7-fiche-changements-air', "Changement de pied au galop pendant le temps de suspension, sans repasser au trot."),
    ('Rectitude', 7, 'g7-fiche-rectitude', "Le cheval est droit : ses postérieurs suivent la trace de ses antérieurs."),
]


def main():
    fiches = set()
    for chemin in CONTENU.glob('galop*.json'):
        fiches |= {f['id'] for f in json.loads(chemin.read_text(encoding='utf-8'))['fiches']}
    vus = set()
    for mot, galop, fiche, _ in MOTS:
        assert fiche is None or fiche in fiches, (mot, fiche)
        assert mot not in vus, mot
        vus.add(mot)
    mots = [{'mot': m, 'definition': d, 'galop': g, **({'fiche': f} if f else {})}
            for m, g, f, d in sorted(MOTS, key=lambda x: x[0].lower())]
    (CONTENU / 'lexique.json').write_text(json.dumps({'mots': mots}, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    print(f'{len(mots)} mots dans le lexique')


if __name__ == '__main__':
    main()
