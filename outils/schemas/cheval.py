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


# Régions des parties du corps : des polygones (repère 1000 × 760) qui
# délimitent chaque partie, pour les questions « Touche … » (le doigt doit
# tomber dans la partie, pas près d'un point) et pour la correction, qui
# montre la partie entière. Une partie peut avoir plusieurs morceaux (par
# exemple le membre proche et le membre éloigné). Quand des régions se
# chevauchent, la plus petite l'emporte (le garrot sur l'épaule, le coude
# sur le passage de sangle…).
def _membre_loin(pts, dx, y_min=492):
    """Morceau visible du membre éloigné (sous le ventre)."""
    return [(x + dx, max(y, y_min)) for x, y in pts]


_AVANT_BRAS = [(302, 478), (368, 478), (360, 576), (312, 576)]
_GENOU = [(310, 572), (360, 572), (356, 608), (316, 608)]
_CANON_ANT = [(316, 606), (354, 606), (350, 662), (320, 662)]
_BOULET_ANT = [(318, 658), (362, 658), (360, 684), (320, 684)]
_PATURON_ANT = [(318, 682), (360, 682), (352, 700), (318, 700)]
_SABOT_ANT = [(312, 694), (354, 694), (352, 728), (312, 728)]
_JAMBE = [(688, 488), (782, 474), (774, 574), (738, 588), (714, 552)]
_JARRET = [(728, 572), (790, 570), (786, 616), (738, 616)]
_CANON_POST = [(738, 612), (776, 612), (772, 664), (740, 664)]
_BOULET_POST = [(736, 660), (780, 660), (774, 690), (740, 690)]
_SABOT_POST = [(734, 692), (770, 692), (768, 728), (732, 728)]

REGIONS = {
    'nuque': [[(198, 100), (236, 104), (254, 130), (236, 146), (206, 144), (190, 120)]],
    'toupet': [[(182, 110), (212, 108), (210, 142), (190, 174), (164, 164), (172, 130)]],
    'front': [[(132, 150), (180, 140), (188, 178), (160, 200), (128, 192)]],
    'chanfrein': [[(128, 192), (160, 200), (142, 252), (118, 278), (90, 272), (100, 240)]],
    'naseaux': [[(82, 268), (118, 270), (124, 300), (94, 304), (78, 292)]],
    'bouche': [[(80, 300), (124, 298), (128, 330), (88, 334)]],
    'ganache': [[(168, 246), (224, 248), (222, 282), (198, 308), (160, 302)]],
    'encolure': [[(226, 140), (252, 128), (290, 150), (332, 186), (366, 226), (382, 246),
                  (344, 296), (304, 352), (288, 378), (276, 330), (256, 292), (236, 268), (220, 250)]],
    'garrot': [[(366, 232), (410, 244), (424, 264), (410, 284), (384, 274)]],
    'epaule': [[(372, 258), (386, 274), (411, 284), (404, 318), (382, 388), (356, 436), (322, 430),
                (296, 396), (292, 376), (304, 352), (344, 296)]],
    'poitrail': [[(278, 366), (292, 376), (296, 396), (322, 430), (326, 456), (304, 468), (280, 436), (270, 398)]],
    'dos': [[(420, 254), (534, 256), (534, 306), (410, 306), (410, 284), (424, 264)]],
    'rein': [[(534, 252), (612, 246), (612, 304), (534, 306)]],
    'hanche': [[(606, 272), (654, 268), (662, 308), (614, 316)]],
    'croupe': [[(612, 244), (700, 242), (756, 260), (770, 300), (744, 306), (662, 308), (654, 268), (612, 272)]],
    'queue': [[(740, 262), (770, 270), (792, 304), (806, 360), (814, 430), (820, 510), (816, 584),
               (796, 632), (770, 600), (768, 530), (766, 460), (760, 400), (756, 340), (746, 296)]],
    'fesse': [[(744, 306), (770, 300), (792, 316), (796, 404), (762, 418)]],
    'cuisse': [[(664, 306), (744, 306), (762, 418), (746, 466), (704, 484), (690, 446)]],
    'flanc': [[(576, 306), (664, 306), (690, 446), (632, 452), (588, 418)]],
    'grasset': [[(672, 452), (708, 446), (716, 494), (684, 506)]],
    'ventre': [[(436, 432), (588, 418), (632, 452), (690, 446), (700, 500), (436, 502)]],
    'passage_de_sangle': [[(364, 404), (424, 410), (436, 432), (436, 502), (366, 502), (364, 472)]],
    'coude': [[(326, 438), (366, 436), (374, 476), (330, 484)]],
    'avant_bras': [_AVANT_BRAS, _membre_loin(_AVANT_BRAS, 40)],
    'genou': [_GENOU, _membre_loin(_GENOU, 40)],
    'canon_anterieur': [_CANON_ANT, _membre_loin(_CANON_ANT, 40)],
    'boulet_anterieur': [_BOULET_ANT, _membre_loin(_BOULET_ANT, 40)],
    'paturon_anterieur': [_PATURON_ANT, _membre_loin(_PATURON_ANT, 40)],
    'sabot_anterieur': [_SABOT_ANT, _membre_loin(_SABOT_ANT, 40)],
    'jambe': [_JAMBE, _membre_loin(_JAMBE, -42)],
    'jarret': [_JARRET, _membre_loin(_JARRET, -42)],
    'canon_posterieur': [_CANON_POST, _membre_loin(_CANON_POST, -42)],
    'boulet_posterieur': [_BOULET_POST, _membre_loin(_BOULET_POST, -42)],
    'sabot_posterieur': [_SABOT_POST, _membre_loin(_SABOT_POST, -42)],
}
REGIONS['criniere'] = [[(x, y) for x, y in CRINIERE]]
