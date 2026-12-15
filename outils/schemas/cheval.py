"""Silhouette du cheval de profil (tête à gauche), en calques séparés.

Les formes sont décrites par des points, lissés en courbes (Catmull-Rom).
Repère : 1000 × 760, sol à y = 720. Le cheval montre son côté gauche :
les membres « proches » (antérieur et postérieur gauches) sont devant,
les membres droits derrière, un peu plus sombres.
"""
import math

LARGEUR, HAUTEUR = 1000, 760

# Corps : tête, encolure, tronc et haut des membres (sans crins).
CORPS = [
    (196, 120), (190, 66), (202, 58), (212, 72), (218, 114),     # oreille
    (244, 124), (290, 148), (332, 184), (366, 226), (388, 248),  # bord supérieur de l'encolure → garrot
    (430, 260), (490, 266), (566, 260), (636, 250),              # dos, rein, croupe
    (700, 254), (750, 270),                                      # attache de la queue
    (778, 304), (788, 352), (782, 398),                          # fesse
    (768, 440), (744, 474), (700, 488),                          # arrière de la cuisse
    (650, 486), (590, 482), (520, 488), (440, 484),              # ventre
    (378, 480), (338, 472),                                      # passage de sangle, coude
    (306, 450), (292, 412), (288, 378),                          # poitrail, pointe de l'épaule
    (280, 340), (262, 300), (242, 270), (226, 256),              # bord inférieur de l'encolure, gorge
    (214, 268), (200, 292), (176, 310), (146, 318),              # ganache, joue
    (116, 324), (100, 320), (90, 306),                           # menton, bouche, bout du nez
    (88, 284), (98, 262), (118, 222), (142, 174), (164, 136),    # chanfrein (droit), front
]

# Membres : le haut est caché dans le corps ; le bas va jusqu'au sabot.
def anterieur(dx=0):
    return [
        (306 + dx, 430), (366 + dx, 430),                                       # haut (dans le corps)
        (364 + dx, 478), (358 + dx, 530), (354 + dx, 572),                     # avant-bras (arrière)
        (351 + dx, 604), (348 + dx, 650), (355 + dx, 670),                     # genou, canon, boulet
        (352 + dx, 690), (344 + dx, 700), (324 + dx, 700),                     # paturon
        (326 + dx, 684), (325 + dx, 664), (325 + dx, 606),                     # boulet, canon (avant)
        (319 + dx, 580), (312 + dx, 530), (304 + dx, 476),                     # genou, avant-bras (avant)
    ]


def posterieur(dx=0):
    return [
        (684 + dx, 440), (772 + dx, 426),                                       # haut (dans le corps)
        (778 + dx, 476), (768 + dx, 540), (772 + dx, 572),                     # jambe (arrière)
        (782 + dx, 594), (772 + dx, 610), (767 + dx, 660), (774 + dx, 676),    # pointe du jarret, canon, boulet
        (768 + dx, 692), (760 + dx, 700), (742 + dx, 700),                     # paturon
        (745 + dx, 684), (743 + dx, 662), (745 + dx, 616),                     # boulet, canon (avant)
        (738 + dx, 592), (716 + dx, 550), (700 + dx, 506), (686 + dx, 470),    # jarret (avant), jambe, grasset
    ]


def sabot(x_talon, x_pince, dx=0):
    """Sabot : talons à droite, pince à gauche, plus basse (le cheval regarde à gauche)."""
    return [(x_talon + dx, 698), (x_talon + 3 + dx, 722), (x_pince - 4 + dx, 722), (x_pince + 4 + dx, 698)]


ANTERIEUR_PROCHE = anterieur(0)
ANTERIEUR_LOIN = anterieur(40)
POSTERIEUR_PROCHE = posterieur(0)
POSTERIEUR_LOIN = posterieur(-42)
SABOTS = {
    'ag': sabot(346, 322, 0), 'ad': sabot(346, 322, 40),
    'pg': sabot(762, 740, 0), 'pd': sabot(762, 740, -42),
}

# Bas des membres (« extrémités ») : sous le genou et le jarret.
def bas_anterieur(dx=0):
    return [(322 + dx, 590), (352 + dx, 590), (348 + dx, 650), (355 + dx, 670), (352 + dx, 690),
            (344 + dx, 700), (324 + dx, 700), (326 + dx, 684), (325 + dx, 664)]


def bas_posterieur(dx=0):
    return [(742 + dx, 604), (776 + dx, 604), (767 + dx, 660), (774 + dx, 676), (768 + dx, 692),
            (760 + dx, 700), (742 + dx, 700), (745 + dx, 684), (743 + dx, 662)]


# Crins
CRINIERE = [
    (196, 116), (214, 110), (240, 120), (284, 146), (328, 184), (368, 226), (394, 246),
    (380, 258), (362, 244), (346, 256), (334, 232), (314, 240), (302, 214), (282, 220),
    (272, 196), (252, 198), (244, 176), (224, 176), (216, 150), (204, 146),
]
OREILLE_LOIN = [(206, 116), (214, 62), (226, 60), (230, 78), (226, 116)]
OEIL = (170, 170)
NASEAU = [(98, 290), (106, 280), (112, 290), (104, 298)]
TOUPET = [(186, 116), (208, 114), (204, 140), (188, 168), (170, 160), (176, 134)]
QUEUE = [
    (744, 268), (766, 276), (786, 306), (798, 360), (806, 430), (812, 510), (808, 580),
    (794, 624), (776, 596), (776, 530), (774, 460), (768, 400), (764, 340), (756, 296),
]

# Marques blanches de la tête (vue de profil : le long du chanfrein).
ETOILE = [(146, 168), (160, 160), (166, 176), (154, 190), (142, 184)]
LISTE = [(150, 140), (174, 144), (152, 196), (128, 248), (112, 286), (90, 290), (96, 262), (118, 214), (138, 172)]
BELLE_FACE = [(146, 132), (184, 140), (172, 190), (146, 246), (126, 300), (112, 326), (84, 318),
              (84, 280), (104, 226), (128, 176)]
LADRE = [(84, 292), (96, 282), (114, 292), (114, 314), (98, 324), (84, 316)]

# Balzanes : hauteur (y) jusqu'où monte le blanc, selon le type.
HAUTEUR_BALZANE = {'principe': 690, 'balzane': 655, 'haut_chaussee': 590}


def catmull_rom(points, fermee=True, tension=0.5):
    """Segments de Bézier cubiques passant par tous les points."""
    n = len(points)
    segments = []
    for i in range(n if fermee else n - 1):
        p0 = points[(i - 1) % n]
        p1 = points[i]
        p2 = points[(i + 1) % n]
        p3 = points[(i + 2) % n]
        c1 = (p1[0] + (p2[0] - p0[0]) * tension / 3, p1[1] + (p2[1] - p0[1]) * tension / 3)
        c2 = (p2[0] - (p3[0] - p1[0]) * tension / 3, p2[1] - (p3[1] - p1[1]) * tension / 3)
        segments.append((p1, c1, c2, p2))
    return segments


def chemin(ctx, points, lisse=True):
    """Ajoute au contexte cairo une forme fermée, lissée ou polygonale."""
    if not lisse:
        ctx.move_to(*points[0])
        for p in points[1:]:
            ctx.line_to(*p)
        ctx.close_path()
        return
    segs = catmull_rom(points)
    ctx.move_to(*segs[0][0])
    for _, c1, c2, p2 in segs:
        ctx.curve_to(*c1, *c2, *p2)
    ctx.close_path()


# Points de repère des parties du corps (pour les schémas légendés et les
# questions « touche la partie »). Coordonnées dans le repère 1000 × 760.
PARTIES = {
    'nuque': (204, 126),
    'toupet': (190, 146),
    'front': (160, 168),
    'chanfrein': (122, 230),
    'naseaux': (104, 290),
    'bouche': (106, 314),
    'ganache': (194, 284),
    'encolure': (276, 252),
    'criniere': (300, 186),
    'garrot': (396, 258),
    'dos': (470, 278),
    'rein': (566, 270),
    'croupe': (728, 276),
    'hanche': (632, 290),
    'queue': (800, 470),
    'fesse': (770, 380),
    'cuisse': (720, 430),
    'grasset': (694, 486),
    'flanc': (620, 380),
    'ventre': (520, 470),
    'passage_de_sangle': (378, 456),
    'poitrail': (300, 420),
    'epaule': (330, 340),
    'coude': (346, 462),
    'avant_bras': (336, 520),
    'genou': (336, 588),
    'canon_anterieur': (334, 626),
    'boulet_anterieur': (338, 674),
    'paturon_anterieur': (336, 690),
    'sabot_anterieur': (330, 712),
    'jambe': (744, 520),
    'jarret': (768, 598),
    'canon_posterieur': (756, 636),
    'boulet_posterieur': (758, 676),
    'sabot_posterieur': (752, 712),
    'couronne_anterieur': (334, 698),
}
