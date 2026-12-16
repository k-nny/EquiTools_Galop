#!/usr/bin/env python3
"""Génère les schémas de l'app (assets/schemas/*.png) et leur index
(assets/schemas/schemas.json : taille et points de repère normalisés).

Les schémas sont dessinés ici, pour l'app : aucun n'est repris d'un livre ou
d'un site. Deux versions de la plupart des schémas :
- « légendé » : pour les fiches, avec les noms des parties ;
- « vierge »  : pour les questions (toucher une partie, nommer un repère).

Usage, depuis la racine du projet :
    pip install cairocffi pillow
    python3 outils/schemas/generer_schemas.py
"""
import json
import math
import random
import sys
from pathlib import Path

import cairocffi as cairo
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cheval as C  # noqa: E402

RACINE = Path(__file__).resolve().parents[2]
SORTIE = RACINE / 'assets' / 'schemas'

ECHELLE = 1.2  # 1000 px de repère → 1200 px d'image
FOND = (0xFB / 255, 0xF8 / 255, 0xF2 / 255)
CHARBON = (0x1D / 255, 0x22 / 255, 0x25 / 255)
OR = (0xB3 / 255, 0x83 / 255, 0x28 / 255)
OR_FONCE = (0x8F / 255, 0x6A / 255, 0x1D / 255)
POLICE = 'Montserrat'

INDEX = {}


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def nouvelle(largeur, hauteur):
    s = cairo.ImageSurface(cairo.FORMAT_RGB24, int(largeur * ECHELLE), int(hauteur * ECHELLE))
    c = cairo.Context(s)
    c.scale(ECHELLE, ECHELLE)
    c.set_source_rgb(*FOND)
    c.paint()
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    return s, c


def enregistrer(nom, surface, largeur, hauteur, reperes=None, regions=None):
    """PNG en palette (formes plates : fichier léger), et entrée d'index."""
    SORTIE.mkdir(parents=True, exist_ok=True)
    tmp = SORTIE / f'.{nom}.png'
    surface.write_to_png(str(tmp))
    img = Image.open(tmp).convert('RGB').quantize(colors=96, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    img.save(SORTIE / f'{nom}.png', optimize=True)
    tmp.unlink()
    entree = {'largeur': largeur, 'hauteur': hauteur}
    if reperes:
        entree['reperes'] = {k: [round(x / largeur, 4), round(y / hauteur, 4)] for k, (x, y) in reperes.items()}
    if regions:
        # Parties délimitées (polygones), pour les questions « Touche … ».
        entree['regions'] = {
            k: [[[round(x / largeur, 4), round(y / hauteur, 4)] for x, y in poly] for poly in polys]
            for k, polys in regions.items()
        }
    INDEX[nom] = entree


def texte(c, chaine, x, y, taille=22, gras=True, couleur=CHARBON, aligne='gauche', halo=True):
    c.select_font_face(POLICE, cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD if gras else cairo.FONT_WEIGHT_NORMAL)
    c.set_font_size(taille)
    avance = c.text_extents(chaine)[4]  # x_advance
    if aligne == 'droite':
        x -= avance
    elif aligne == 'centre':
        x -= avance / 2
    # Halo clair : le texte reste lisible s'il passe sur un trait.
    if halo:
        c.move_to(x, y)
        c.text_path(chaine)
        c.set_source_rgb(*FOND)
        c.set_line_width(5)
        c.stroke()
    c.move_to(x, y)
    c.set_source_rgb(*couleur)
    c.show_text(chaine)
    return avance


def legende(c, chaine, point, ancre, aligne='gauche', taille=21):
    """Point doré sur la partie, trait fin jusqu'au nom."""
    c.set_source_rgb(*OR_FONCE)
    c.set_line_width(1.6)
    c.move_to(*point)
    c.line_to(*ancre)
    c.stroke()
    c.arc(*point, 5, 0, 2 * math.pi)
    c.set_source_rgb(*OR)
    c.fill_preserve()
    c.set_source_rgb(*FOND)
    c.set_line_width(1.5)
    c.stroke()
    dx = 8 if aligne == 'gauche' else -8
    texte(c, chaine, ancre[0] + dx, ancre[1] + 7, taille=taille, aligne=aligne)


def titre(c, chaine, largeur):
    texte(c, chaine, largeur / 2, 44, taille=26, aligne='centre')


# ---------------------------------------------------------------------------
# Cheval de profil
# ---------------------------------------------------------------------------

JAMBES = {'ag': C.ANTERIEUR_PROCHE, 'ad': C.ANTERIEUR_LOIN, 'pg': C.POSTERIEUR_PROCHE, 'pd': C.POSTERIEUR_LOIN}
BAS = {'ag': C.bas_anterieur(0), 'ad': C.bas_anterieur(40), 'pg': C.bas_posterieur(0), 'pd': C.bas_posterieur(-42)}

ROBES = {
    # corps, crins, extrémités (None : comme le corps), motif
    'alezan': ('#A8542A', '#C9783F', None, None),
    'alezan-brule': ('#6E3018', '#7E3E22', None, None),
    'bai': ('#8A4A24', '#1B1512', '#1B1512', None),
    'bai-brun': ('#4A2A1C', '#141010', '#141010', None),
    'noir': ('#1E1B1A', '#121010', '#121010', None),
    'gris': ('#B8B6B2', '#E9E7E3', '#8E8C88', 'pommele'),
    'gris-fonce': ('#77746F', '#C9C6C0', '#4E4B47', 'pommele'),
    'isabelle': ('#D2AE73', '#1B1512', '#1B1512', 'raie'),
    'palomino': ('#D9A64E', '#F3E9D2', None, None),
    'souris': ('#8C877C', '#1B1916', '#1B1916', 'raie'),
    'pie-noir': ('#1E1B1A', '#121010', '#121010', 'pie'),
    'pie-alezan': ('#A8542A', '#C9783F', None, 'pie'),
    'pie-bai': ('#8A4A24', '#1B1512', '#1B1512', 'pie'),
    'rouan': ('#8A4A24', '#1B1512', '#1B1512', 'rouan'),
    'aubere': ('#A8542A', '#B9683A', None, 'rouan'),
}


def assombrir(couleur, f=0.78):
    return tuple(v * f for v in couleur)


# Traits anatomiques (repère 1000 × 760) : ils délimitent les parties du
# corps sur le schéma, aux mêmes limites que les régions de cheval.REGIONS.
# Chaque trait : liste de points lissés (courbe ouverte).
TRAITS_ANATOMIE = [
    [(382, 250), (346, 294), (312, 342), (294, 372)],            # épaule : bord avant (avec l'encolure)
    [(410, 266), (404, 318), (384, 386), (358, 434)],            # épaule : bord arrière
    [(292, 362), (302, 382), (298, 400), (288, 404)],            # pointe de l'épaule
    [(300, 402), (318, 428), (326, 452)],                        # épaule / poitrail
    [(334, 446), (352, 440), (366, 452), (368, 472)],            # coude
    [(612, 276), (634, 268), (656, 276), (662, 300)],            # pointe de la hanche
    [(664, 306), (680, 380), (692, 448)],                        # avant de la cuisse (flanc)
    [(746, 308), (756, 362), (762, 416)],                        # fesse / cuisse
    [(676, 458), (692, 450), (708, 456)],                        # grasset
    [(440, 434), (520, 424), (588, 420), (632, 450)],            # bas des côtes (ventre)
    [(586, 310), (580, 360), (590, 418)],                        # creux du flanc
]
# Côtes : traits plus discrets (ce ne sont pas des limites de parties).
TRAITS_COTES = [
    [(470, 330), (484, 372), (480, 412)],
    [(510, 324), (522, 368), (518, 410)],
    [(548, 322), (556, 364), (554, 408)],
]


def courbe_ouverte(c, pts):
    """Courbe lissée passant par les points, sans boucle aux extrémités."""
    pts = [pts[0]] + list(pts) + [pts[-1]]
    c.move_to(*pts[1])
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        c.curve_to(*c1, *c2, *p2)


def dessiner_traits_anatomie(c, corps):
    c.save()
    C.chemin(c, C.CORPS)
    c.clip()
    c.set_source_rgba(*assombrir(corps, 0.62), 0.9)
    c.set_line_width(3)
    for pts in TRAITS_ANATOMIE:
        courbe_ouverte(c, pts)
        c.stroke()
    c.set_source_rgba(*assombrir(corps, 0.75), 0.6)
    c.set_line_width(2)
    for pts in TRAITS_COTES:
        courbe_ouverte(c, pts)
        c.stroke()
    c.restore()


def dessiner_cheval(c, robe='bai', marques=(), balzanes=None, contour=True, details=False):
    corps_hex, crins_hex, ext_hex, motif = ROBES[robe]
    corps, crins = rgb(corps_hex), rgb(crins_hex)
    ext = rgb(ext_hex) if ext_hex else corps
    balzanes = balzanes or {}
    blanc = (0.98, 0.97, 0.95)
    sabot = (0.22, 0.21, 0.2)

    loin = [('queue', C.QUEUE, crins, True), ('oreille', C.OREILLE_LOIN, assombrir(corps), True),
            ('ad', C.ANTERIEUR_LOIN, assombrir(corps), True), ('pd', C.POSTERIEUR_LOIN, assombrir(corps), True)]
    pres = [('corps', C.CORPS, corps, True), ('ag', C.ANTERIEUR_PROCHE, corps, True), ('pg', C.POSTERIEUR_PROCHE, corps, True)]
    sabots_loin = [C.SABOTS['ad'], C.SABOTS['pd']]
    sabots_pres = [C.SABOTS['ag'], C.SABOTS['pg']]
    crins_formes = [C.CRINIERE, C.TOUPET]

    # Contour extérieur unique : tous les traits d'abord, recouverts ensuite.
    if contour:
        c.set_source_rgb(*CHARBON)
        c.set_line_width(4.5)
        for _, pts, _, lisse in loin + pres:
            C.chemin(c, pts, lisse)
            c.stroke()
        for pts in sabots_loin + sabots_pres:
            C.chemin(c, pts, False)
            c.stroke()
        for pts in crins_formes:
            C.chemin(c, pts)
            c.stroke()

    def jambe(cle, pts, couleur):
        C.chemin(c, pts)
        c.set_source_rgb(*couleur)
        c.fill()
        loin_ = cle in ('ad', 'pd')
        if ext is not corps:
            c.save()
            C.chemin(c, pts)
            c.clip()
            C.chemin(c, BAS[cle])
            c.set_source_rgb(*(assombrir(ext, 0.9) if loin_ else ext))
            c.fill()
            c.restore()
        if cle in balzanes:
            c.save()
            C.chemin(c, pts)
            c.clip()
            c.rectangle(0, C.HAUTEUR_BALZANE[balzanes[cle]], 1000, 120)
            c.set_source_rgb(*(assombrir(blanc, 0.93) if loin_ else blanc))
            c.fill()
            c.restore()

    for cle, pts, couleur, _ in loin:
        if cle in ('ad', 'pd'):
            jambe(cle, pts, couleur)
        else:
            C.chemin(c, pts)
            c.set_source_rgb(*couleur)
            c.fill()
    for pts in sabots_loin:
        C.chemin(c, pts, False)
        c.set_source_rgb(*assombrir(sabot, 0.8))
        c.fill()

    C.chemin(c, C.CORPS)
    c.set_source_rgb(*corps)
    c.fill()
    jambe('ag', C.ANTERIEUR_PROCHE, corps)
    jambe('pg', C.POSTERIEUR_PROCHE, corps)
    for pts in sabots_pres:
        C.chemin(c, pts, False)
        c.set_source_rgb(*sabot)
        c.fill()

    # Motifs de robe, limités au corps.
    alea = random.Random(7)
    if motif == 'pie':
        c.save()
        C.chemin(c, C.CORPS)
        c.clip()
        c.set_source_rgb(*blanc)
        for pts in ([(400, 300), (470, 280), (540, 320), (560, 420), (500, 470), (430, 450), (390, 380)],
                    [(640, 300), (700, 290), (760, 350), (740, 430), (680, 470), (630, 410)],
                    [(290, 380), (330, 360), (360, 420), (330, 470), (296, 440)]):
            C.chemin(c, pts)
            c.fill()
        c.restore()
    elif motif == 'pommele':
        c.save()
        C.chemin(c, C.CORPS)
        c.clip()
        for _ in range(70):
            x, y = alea.uniform(380, 770), alea.uniform(270, 470)
            r = alea.uniform(9, 17)
            c.arc(x, y, r, 0, 2 * math.pi)
            c.set_source_rgba(*assombrir(corps, 0.82), 0.55)
            c.fill()
        c.restore()
    elif motif == 'rouan':
        c.save()
        C.chemin(c, C.CORPS)
        c.clip()
        for _ in range(2200):
            x, y = alea.uniform(250, 790), alea.uniform(240, 490)
            # Moins de poils blancs vers l'encolure : la tête reste foncée.
            if x < 380 and alea.random() > (x - 250) / 130:
                continue
            c.arc(x, y, alea.uniform(1.4, 2.6), 0, 2 * math.pi)
            c.set_source_rgba(0.96, 0.95, 0.92, 0.85)
            c.fill()
        c.restore()
    elif motif == 'raie':
        c.save()
        C.chemin(c, C.CORPS)
        c.clip()
        c.set_source_rgb(*crins)
        c.set_line_width(9)
        c.move_to(396, 266)
        c.curve_to(480, 278, 600, 268, 740, 280)
        c.stroke()
        c.restore()

    if details:
        dessiner_traits_anatomie(c, corps)

    for pts in crins_formes:
        C.chemin(c, pts)
        c.set_source_rgb(*crins)
        c.fill()

    # Marques de tête, sous le toupet.
    c.set_source_rgb(*blanc)
    for marque, pts in (('etoile', C.ETOILE), ('liste', C.LISTE), ('belle_face', C.BELLE_FACE)):
        if marque in marques:
            c.save()
            C.chemin(c, C.CORPS)
            c.clip()
            C.chemin(c, pts)
            c.fill()
            c.restore()
    if 'ladre' in marques:
        C.chemin(c, C.LADRE)
        c.set_source_rgb(*rgb('#E8B4A8'))
        c.fill()
    if any(m in marques for m in ('etoile', 'liste', 'belle_face')):
        C.chemin(c, C.TOUPET)
        c.set_source_rgb(*crins)
        c.fill()

    # Œil, naseau, bouche.
    sombre = (0.07, 0.06, 0.05)
    c.save()
    c.translate(*C.OEIL)
    c.scale(9, 6)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()
    c.set_source_rgb(*sombre)
    c.fill()
    C.chemin(c, C.NASEAU)
    c.fill()
    c.set_line_width(2.5)
    c.move_to(92, 310)
    c.curve_to(100, 312, 110, 312, 118, 308)
    c.stroke()


def cheval_seul(nom, regions=False, **robe):
    s, c = nouvelle(C.LARGEUR, C.HAUTEUR)
    dessiner_cheval(c, **robe)
    enregistrer(nom, s, C.LARGEUR, C.HAUTEUR, reperes=C.PARTIES, regions=C.REGIONS if regions else None)


def cheval_legende(nom, titre_schema, legendes):
    larg, haut = 1300, 800
    s, c = nouvelle(larg, haut)
    c.save()
    c.translate(150, 40)
    dessiner_cheval(c, robe='bai', details=True)
    c.restore()
    titre(c, titre_schema, larg)
    for chaine, partie, ancre, aligne in legendes:
        x, y = C.PARTIES[partie]
        legende(c, chaine, (x + 150, y + 40), ancre, aligne)
    enregistrer(nom, s, larg, haut)


def schemas_cheval():
    # Schéma des questions « Touche … » : traits anatomiques et parties délimitées.
    cheval_seul('cheval', regions=True, robe='bai', details=True)
    # Parties à connaître au Galop 1.
    cheval_legende('cheval-parties-g1', 'Les parties du cheval (Galop 1)', [
        ('Toupet', 'toupet', (240, 150), 'droite'),
        ('Chanfrein', 'chanfrein', (150, 270), 'droite'),
        ('Naseaux', 'naseaux', (150, 350), 'droite'),
        ('Encolure', 'encolure', (460, 115), 'gauche'),
        ('Crinière', 'criniere', (500, 160), 'gauche'),
        ('Garrot', 'garrot', (640, 200), 'gauche'),
        ('Dos', 'dos', (720, 250), 'gauche'),
        ('Croupe', 'croupe', (1000, 230), 'gauche'),
        ('Queue', 'queue', (1060, 520), 'gauche'),
        ('Poitrail', 'poitrail', (250, 480), 'droite'),
        ('Ventre', 'ventre', (700, 600), 'gauche'),
        ('Antérieur', 'avant_bras', (250, 590), 'droite'),
        ('Postérieur', 'jambe', (1010, 600), 'gauche'),
        ('Sabot', 'sabot_anterieur', (250, 760), 'droite'),
    ])
    # Parties plus précises (Galop 3).
    cheval_legende('cheval-parties-g3', 'L’extérieur du cheval (Galop 3)', [
        ('Nuque', 'nuque', (450, 100), 'gauche'),
        ('Ganache', 'ganache', (150, 400), 'droite'),
        ('Épaule', 'epaule', (190, 470), 'droite'),
        ('Coude', 'coude', (250, 560), 'droite'),
        ('Avant-bras', 'avant_bras', (250, 610), 'droite'),
        ('Genou', 'genou', (250, 660), 'droite'),
        ('Canon', 'canon_anterieur', (250, 700), 'droite'),
        ('Boulet', 'boulet_anterieur', (250, 740), 'droite'),
        ('Paturon', 'paturon_anterieur', (420, 785), 'gauche'),
        ('Garrot', 'garrot', (560, 190), 'gauche'),
        ('Rein', 'rein', (760, 230), 'gauche'),
        ('Hanche', 'hanche', (830, 280), 'gauche'),
        ('Flanc', 'flanc', (690, 560), 'gauche'),
        ('Fesse', 'fesse', (1010, 400), 'gauche'),
        ('Cuisse', 'cuisse', (1050, 470), 'gauche'),
        ('Grasset', 'grasset', (720, 640), 'gauche'),
        ('Jambe', 'jambe', (1050, 560), 'gauche'),
        ('Jarret', 'jarret', (1050, 640), 'gauche'),
        ('Canon', 'canon_posterieur', (1050, 690), 'gauche'),
        ('Boulet', 'boulet_posterieur', (1050, 740), 'gauche'),
    ])


def schemas_robes():
    for robe in ROBES:
        cheval_seul(f'robe-{robe}', robe=robe)
    # Marques blanches, sur un bai (les marques se voient bien).
    cheval_seul('marque-etoile', robe='bai', marques=('etoile',))
    cheval_seul('marque-liste', robe='bai', marques=('liste',))
    cheval_seul('marque-belle-face', robe='alezan', marques=('belle_face',))
    cheval_seul('marque-ladre', robe='alezan', marques=('belle_face', 'ladre'))
    cheval_seul('marque-principe', robe='bai', balzanes={'ag': 'principe'})
    cheval_seul('marque-balzane', robe='bai', balzanes={'ag': 'balzane'})
    cheval_seul('marque-haut-chaussee', robe='bai', balzanes={'pg': 'haut_chaussee'})
    cheval_seul('marque-balzane-pd', robe='alezan', balzanes={'pd': 'balzane'}, marques=('liste',))
    cheval_seul('marque-quatre', robe='alezan-brule', marques=('liste',),
                balzanes={'ag': 'balzane', 'ad': 'balzane', 'pg': 'haut_chaussee', 'pd': 'balzane'})


# ---------------------------------------------------------------------------
# Pied
# ---------------------------------------------------------------------------

def dessiner_dessous(c, ox, oy, k=1.0):
    """Pied vu de dessous, pince en haut. Renvoie les repères."""
    def P(x, y):
        return (ox + x * k, oy + y * k)
    paroi = [P(0, -150), P(95, -128), P(140, -40), P(128, 70), P(92, 140), P(55, 150), P(30, 118),
             P(-30, 118), P(-55, 150), P(-92, 140), P(-128, 70), P(-140, -40), P(-95, -128)]
    ligne_blanche = [P(0, -132), P(82, -112), P(122, -36), P(110, 62), P(78, 124), P(40, 110),
                     P(-40, 110), P(-78, 124), P(-110, 62), P(-122, -36), P(-82, -112)]
    sole = [P(0, -122), P(76, -104), P(114, -34), P(102, 58), P(72, 116), P(40, 104),
            P(-40, 104), P(-72, 116), P(-102, 58), P(-114, -34), P(-76, -104)]
    fourchette = [P(0, -20), P(44, 92), P(52, 138), P(20, 124), P(0, 100), P(-20, 124), P(-52, 138), P(-44, 92)]
    c.set_source_rgb(*CHARBON)
    c.set_line_width(4)
    C.chemin(c, paroi)
    c.stroke_preserve()
    c.set_source_rgb(*rgb('#6B6158'))
    c.fill()
    C.chemin(c, ligne_blanche)
    c.set_source_rgb(*rgb('#EDE3CC'))
    c.fill()
    C.chemin(c, sole)
    c.set_source_rgb(*rgb('#B9A98F'))
    c.fill()
    C.chemin(c, fourchette)
    c.set_source_rgb(*rgb('#8E7C67'))
    c.fill_preserve()
    c.set_source_rgb(*CHARBON)
    c.set_line_width(2)
    c.stroke()
    # Lacunes (sillons de part et d'autre de la fourchette).
    c.set_line_width(3)
    for s in (1, -1):
        c.move_to(*P(s * 10, -10))
        c.curve_to(*P(s * 40, 40), *P(s * 58, 100), *P(s * 62, 132))
        c.stroke()
    return {
        'pince': P(0, -140), 'quartier': P(-134, 10), 'talon': P(-70, 140), 'paroi': P(118, -88),
        'ligne_blanche': P(104, 20), 'sole': P(-70, -40), 'fourchette': P(0, 60), 'lacune': P(-52, 90),
    }


def dessiner_profil_pied(c, ox, oy, k=1.0):
    def P(x, y):
        return (ox + x * k, oy + y * k)
    paturon = [P(-20, -200), P(26, -200), P(40, -110), P(48, -60), P(-40, -60), P(-28, -110)]
    sabot = [P(-48, -60), P(56, -60), P(96, 70), P(-70, 70), P(-60, 10)]
    couronne = [P(-48, -60), P(56, -60), P(62, -44), P(-52, -44)]
    c.set_source_rgb(*CHARBON)
    c.set_line_width(4)
    for f in (paturon, sabot):
        C.chemin(c, f, False)
        c.stroke()
    C.chemin(c, paturon, False)
    c.set_source_rgb(*rgb('#8A4A24'))
    c.fill()
    C.chemin(c, sabot, False)
    c.set_source_rgb(*rgb('#5E544B'))
    c.fill()
    C.chemin(c, couronne, False)
    c.set_source_rgb(*rgb('#D8C9A8'))
    c.fill()
    c.set_source_rgb(*rgb('#4A423B'))
    c.set_line_width(2)
    for i in range(4):
        y = -30 + i * 24
        c.move_to(*P(-56 + i * 4, y))
        c.line_to(*P(60 + i * 10, y))
        c.stroke()
    return {'couronne': P(10, -52), 'paroi': P(20, 10), 'pince': P(92, 60), 'talon': P(-66, 50), 'paturon': P(6, -130)}


def schemas_pied():
    larg, haut = 1320, 620
    s, c = nouvelle(larg, haut)
    titre(c, 'Le pied du cheval', larg)
    r1 = dessiner_profil_pied(c, 330, 360, 1.5)
    r2 = dessiner_dessous(c, 860, 350, 1.5)
    texte(c, 'De profil (pince à droite)', 330, 590, 19, False, aligne='centre')
    texte(c, 'Vu de dessous (pince en haut)', 860, 600, 19, False, aligne='centre')
    legende(c, 'Paturon', r1['paturon'], (180, 150), 'droite')
    legende(c, 'Couronne', r1['couronne'], (180, 250), 'droite')
    legende(c, 'Paroi', r1['paroi'], (180, 360), 'droite')
    legende(c, 'Talons', r1['talon'], (180, 470), 'droite')
    legende(c, 'Pince', r1['pince'], (500, 520), 'gauche')
    legende(c, 'Pince', r2['pince'], (1090, 110), 'gauche')
    legende(c, 'Paroi', r2['paroi'], (1090, 190), 'gauche')
    legende(c, 'Ligne blanche', r2['ligne_blanche'], (1090, 300), 'gauche')
    legende(c, 'Sole', r2['sole'], (660, 250), 'droite')
    legende(c, 'Quartier', r2['quartier'], (660, 380), 'droite')
    legende(c, 'Fourchette', r2['fourchette'], (1090, 420), 'gauche')
    legende(c, 'Lacune', r2['lacune'], (660, 470), 'droite')
    legende(c, 'Talons', r2['talon'], (660, 560), 'droite')
    enregistrer('pied-parties', s, larg, haut)

    larg, haut = 600, 560
    s, c = nouvelle(larg, haut)
    reperes = dessiner_dessous(c, 300, 270, 1.6)
    enregistrer('pied-dessous', s, larg, haut, reperes=reperes)


# ---------------------------------------------------------------------------
# Allures (succession des posers, vue de dessus)
# ---------------------------------------------------------------------------

TEMPS_COULEURS = ['#B38328', '#2E6E8E', '#8E3B46', '#4E7A3A']


def panneau_allure(c, ox, oy, nom, temps, note):
    texte(c, nom, ox, oy - 178, 24, aligne='centre')
    # Silhouette vue de dessus.
    c.set_source_rgba(*CHARBON, 0.12)
    c.save()
    c.translate(ox, oy)
    c.scale(70, 125)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()
    c.fill()
    texte(c, 'tête', ox, oy - 132, 15, False, aligne='centre')
    pos = {'AG': (-45, -80), 'AD': (45, -80), 'PG': (-45, 85), 'PD': (45, 85)}
    for i, groupe in enumerate(temps):
        for m in groupe:
            x, y = pos[m]
            c.arc(ox + x, oy + y, 27, 0, 2 * math.pi)
            c.set_source_rgb(*rgb(TEMPS_COULEURS[i]))
            c.fill()
            texte(c, str(i + 1), ox + x, oy + y + 8, 22, couleur=(1, 1, 1), aligne='centre', halo=False)
            texte(c, m, ox + x + (56 if x > 0 else -56), oy + y + 7, 17, False, aligne='centre')
    texte(c, note, ox, oy + 170, 18, False, aligne='centre')


def schemas_allures():
    larg, haut = 1200, 560
    s, c = nouvelle(larg, haut)
    titre(c, 'L’ordre des posers (chiffres = temps)', larg)
    panneau_allure(c, 200, 300, 'Pas : 4 temps', [['PG'], ['AG'], ['PD'], ['AD']], 'allure marchée')
    panneau_allure(c, 600, 300, 'Trot : 2 temps', [['AG', 'PD'], ['AD', 'PG']], 'par diagonaux + suspension')
    panneau_allure(c, 1000, 300, 'Galop à gauche : 3 temps', [['PD'], ['PG', 'AD'], ['AG']], 'puis suspension')
    enregistrer('allures', s, larg, haut)


# ---------------------------------------------------------------------------
# Obstacles (vue de profil, le cheval arrive par la gauche)
# ---------------------------------------------------------------------------

def chandelier(c, x, sol, haut):
    c.set_source_rgb(*CHARBON)
    c.rectangle(x - 6, sol - haut, 12, haut)
    c.fill()
    c.rectangle(x - 22, sol - 6, 44, 6)
    c.fill()


def barre(c, x1, y1, x2, y2, couleur='#B38328'):
    c.set_line_width(11)
    c.set_source_rgb(*CHARBON)
    c.move_to(x1, y1)
    c.line_to(x2, y2)
    c.stroke()
    c.set_line_width(7)
    c.set_source_rgb(*rgb(couleur))
    c.move_to(x1, y1)
    c.line_to(x2, y2)
    c.stroke()


def dessiner_obstacle(c, ox, sol, type_):
    """Vue de profil : un plan = une barre vue en bout (rond). Hauteurs en px."""
    def plan(x, hauteurs):
        chandelier(c, x, sol, max(hauteurs) + 30)
        for h in hauteurs:
            c.arc(x + 10, sol - h, 9, 0, 2 * math.pi)
            c.set_source_rgb(*rgb('#B38328'))
            c.fill_preserve()
            c.set_source_rgb(*CHARBON)
            c.set_line_width(2.5)
            c.stroke()
    c.set_source_rgb(*rgb('#CDBF9F'))
    c.rectangle(ox - 130, sol, 260, 8)
    c.fill()
    if type_ == 'croix':
        # Vue de face : deux barres croisées entre deux chandeliers.
        chandelier(c, ox - 90, sol, 140)
        chandelier(c, ox + 90, sol, 140)
        barre(c, ox - 84, sol - 120, ox + 84, sol - 10)
        barre(c, ox - 84, sol - 10, ox + 84, sol - 120, '#2E6E8E')
    elif type_ == 'vertical':
        plan(ox, [40, 85, 130])
    elif type_ == 'oxer-montant':
        plan(ox - 40, [60, 110])
        plan(ox + 40, [80, 135])
    elif type_ == 'oxer-carre':
        plan(ox - 40, [70, 130])
        plan(ox + 40, [70, 130])
    elif type_ == 'triple-barre':
        plan(ox - 70, [50])
        plan(ox, [95])
        plan(ox + 70, [140])


OBSTACLES = [('croix', 'Croix', 'vue de face'), ('vertical', 'Vertical', 'un seul plan'),
             ('oxer-montant', 'Oxer montant', 'barre arrière plus haute'),
             ('oxer-carre', 'Oxer carré', 'deux plans à la même hauteur'),
             ('triple-barre', 'Triple barre', 'trois plans croissants')]


def schemas_obstacles():
    larg, haut = 1500, 440
    s, c = nouvelle(larg, haut)
    titre(c, 'Les obstacles (de profil, le cheval arrive par la gauche)', larg)
    for i, (cle, nom, note) in enumerate(OBSTACLES):
        ox = 150 + i * 300
        dessiner_obstacle(c, ox, 320, cle)
        texte(c, nom, ox, 372, 22, aligne='centre')
        texte(c, note, ox, 400, 16, False, aligne='centre')
    enregistrer('obstacles', s, larg, haut)
    for cle, _, _ in OBSTACLES:
        s, c = nouvelle(400, 260)
        dessiner_obstacle(c, 200, 220, cle)
        enregistrer(f'obstacle-{cle}', s, 400, 260)


def schemas_distances():
    larg, haut = 1300, 460
    s, c = nouvelle(larg, haut)
    titre(c, 'Une ligne à une foulée (cheval)', larg)
    sol = 340
    c.set_source_rgb(*rgb('#CDBF9F'))
    c.rectangle(60, sol, 1180, 8)
    c.fill()
    x1, x2 = 260, 1040
    for x in (x1, x2):
        chandelier(c, x, sol, 150)
        for h in (50, 95, 135):
            c.arc(x + 10, sol - h, 9, 0, 2 * math.pi)
            c.set_source_rgb(*rgb('#B38328'))
            c.fill()
    # Trajectoire : saut, réception, foulée, battue, saut.
    pts = [(120, sol), (260, sol - 200), (400, sol), (650, sol - 90), (900, sol), (1040, sol - 200), (1180, sol)]
    c.set_source_rgb(*OR_FONCE)
    c.set_line_width(3)
    c.set_dash([10, 8])
    c.move_to(*pts[0])
    for i in range(1, len(pts) - 1, 2):
        c.curve_to(pts[i][0], pts[i][1], pts[i][0], pts[i][1], *pts[i + 1])
    c.stroke()
    c.set_dash([])
    for x in (400, 900):
        c.arc(x, sol, 7, 0, 2 * math.pi)
        c.set_source_rgb(*CHARBON)
        c.fill()

    def cote(xa, xb, y, chaine):
        c.set_source_rgb(*CHARBON)
        c.set_line_width(2)
        c.move_to(xa, y)
        c.line_to(xb, y)
        c.stroke()
        for x in (xa, xb):
            c.move_to(x, y - 8)
            c.line_to(x, y + 8)
            c.stroke()
        texte(c, chaine, (xa + xb) / 2, y + 30, 18, aligne='centre')

    cote(x1, 400, 390, 'réception ≈ 1,75 m')
    cote(400, 900, 390, 'une foulée ≈ 3,50 m')
    cote(900, x2, 390, 'battue ≈ 1,75 m')
    texte(c, 'Distance totale ≈ 7 m (deux foulées : ≈ 10,50 m)', larg / 2, 96, 20, False, aligne='centre')
    enregistrer('distances', s, larg, haut)


# ---------------------------------------------------------------------------
# Aplombs (antérieur)
# ---------------------------------------------------------------------------

def membre_profil(c, ox, sol, inclinaison):
    """Antérieur de profil schématisé ; inclinaison en px au sol (+ : vers l'avant)."""
    haut = sol - 300
    # Verticale de référence.
    c.set_source_rgba(*OR_FONCE, 0.9)
    c.set_line_width(2)
    c.set_dash([8, 6])
    c.move_to(ox, haut - 20)
    c.line_to(ox, sol + 10)
    c.stroke()
    c.set_dash([])
    bas = ox - inclinaison
    genou = (ox + (bas - ox) * 0.45, haut + 135)
    pts = [(ox - 26, haut), (ox + 26, haut), (genou[0] + 16, genou[1]), (bas + 12, sol - 30),
           (bas + 20, sol), (bas - 30, sol), (bas - 14, sol - 30), (genou[0] - 16, genou[1])]
    C.chemin(c, pts, False)
    c.set_source_rgb(*rgb('#8A4A24'))
    c.fill_preserve()
    c.set_source_rgb(*CHARBON)
    c.set_line_width(3)
    c.stroke()


def membre_face(c, ox, sol, rotation):
    """Paire d'antérieurs vue de face ; rotation des pinces (+ : vers l'extérieur)."""
    for s in (-1, 1):
        x = ox + s * 45
        c.set_source_rgb(*rgb('#8A4A24'))
        c.rectangle(x - 15, sol - 280, 30, 260)
        c.fill()
        c.save()
        c.translate(x, sol - 10)
        c.rotate(-s * rotation)
        c.rectangle(-22, -12, 44, 24)
        c.set_source_rgb(0.22, 0.21, 0.2)
        c.fill()
        c.move_to(0, 0)
        c.line_to(0, 34)
        c.set_source_rgb(*OR_FONCE)
        c.set_line_width(3)
        c.stroke()
        c.restore()


def schemas_aplombs():
    larg, haut = 1300, 520
    s, c = nouvelle(larg, haut)
    titre(c, 'Les aplombs de l’antérieur', larg)
    sol = 430
    for i, (inc, nom) in enumerate([(0, 'Régulier'), (70, 'Campé'), (-70, 'Sous lui')]):
        ox = 120 + i * 230
        membre_profil(c, ox, sol, inc)
        texte(c, nom, ox, sol + 50, 20, aligne='centre')
    texte(c, 'De profil (l’avant du cheval à gauche)', 350, 96, 20, False, aligne='centre')
    for i, (rot, nom) in enumerate([(0, 'Régulier'), (0.45, 'Panard'), (-0.45, 'Cagneux')]):
        ox = 790 + i * 200
        membre_face(c, ox, sol, rot)
        texte(c, nom, ox, sol + 50, 20, aligne='centre')
    texte(c, 'De face (trait doré : axe de la pince)', 990, 96, 20, False, aligne='centre')
    enregistrer('aplombs', s, larg, haut)
    for inc, nom in [(0, 'regulier'), (70, 'campe'), (-70, 'sous-lui')]:
        s, c = nouvelle(300, 420)
        membre_profil(c, 150, 380, inc)
        enregistrer(f'aplomb-profil-{nom}', s, 300, 420)
    for rot, nom in [(0, 'regulier'), (0.45, 'panard'), (-0.45, 'cagneux')]:
        s, c = nouvelle(300, 420)
        membre_face(c, 150, 380, rot)
        enregistrer(f'aplomb-face-{nom}', s, 300, 420)


# ---------------------------------------------------------------------------
# Selle et filet
# ---------------------------------------------------------------------------

def dessiner_selle(c, ox, oy):
    cuir = rgb('#5A3420')
    cuir_clair = rgb('#7A4A2E')

    def P(x, y):
        return (ox + x, oy + y)
    # Tapis.
    C.chemin(c, [P(-250, -14), P(240, -34), P(258, 150), P(-236, 166)], False)
    c.set_source_rgb(*rgb('#E9E2D3'))
    c.fill_preserve()
    c.set_source_rgb(*CHARBON)
    c.set_line_width(3)
    c.stroke()
    # Arçon : pommeau (gauche), siège, troussequin (droite).
    siege = [P(-200, -60), P(-170, -110), P(-130, -60), P(-40, -20), P(60, -22), P(160, -70),
             P(200, -112), P(222, -70), P(190, 10), P(-180, 20)]
    C.chemin(c, siege)
    c.set_source_rgb(*cuir)
    c.fill_preserve()
    c.set_source_rgb(*CHARBON)
    c.stroke()
    # Quartier et taquet.
    quartier = [P(-150, 0), P(20, 0), P(40, 230), P(-110, 240), P(-170, 120)]
    C.chemin(c, quartier)
    c.set_source_rgb(*cuir_clair)
    c.fill_preserve()
    c.set_source_rgb(*CHARBON)
    c.stroke()
    # Étrivière et étrier.
    c.set_source_rgb(*rgb('#3E2416'))
    c.set_line_width(14)
    c.move_to(*P(-90, 10))
    c.line_to(*P(-80, 300))
    c.stroke()
    c.set_source_rgb(*rgb('#9DA3A6'))
    c.set_line_width(8)
    c.move_to(*P(-112, 300))
    c.line_to(*P(-48, 300))
    c.curve_to(*P(-44, 330), *P(-40, 360), *P(-52, 372))
    c.line_to(*P(-108, 372))
    c.curve_to(*P(-120, 360), *P(-116, 330), *P(-112, 300))
    c.stroke()
    # Sangle.
    c.set_source_rgb(*rgb('#D9CFBF'))
    c.rectangle(*P(-30, 230), 44, 170)
    c.fill()
    c.set_source_rgb(*CHARBON)
    c.set_line_width(2)
    c.rectangle(*P(-30, 230), 44, 170)
    c.stroke()
    return {
        'pommeau': P(-172, -100), 'siege': P(10, -14), 'troussequin': P(200, -100), 'quartier': P(-60, 150),
        'etriviere': P(-86, 160), 'etrier': P(-80, 350), 'sangle': P(-8, 330), 'tapis': P(220, 110),
    }


def schemas_selle():
    larg, haut = 1100, 640
    s, c = nouvelle(larg, haut)
    titre(c, 'La selle', larg)
    r = dessiner_selle(c, 560, 230)
    legende(c, 'Pommeau', r['pommeau'], (230, 120), 'droite')
    legende(c, 'Siège', r['siege'], (600, 110), 'gauche')
    legende(c, 'Troussequin', r['troussequin'], (900, 120), 'gauche')
    legende(c, 'Quartier', r['quartier'], (250, 330), 'droite')
    legende(c, 'Étrivière', r['etriviere'], (250, 430), 'droite')
    legende(c, 'Étrier', r['etrier'], (250, 590), 'droite')
    legende(c, 'Sangle', r['sangle'], (760, 560), 'gauche')
    legende(c, 'Tapis', r['tapis'], (900, 380), 'gauche')
    enregistrer('selle-parties', s, larg, haut)
    s, c = nouvelle(700, 640)
    r = dessiner_selle(c, 360, 230)
    enregistrer('selle', s, 700, 640, reperes=r)


def dessiner_tete_filet(c, ox, oy, k=2.0):
    """Tête du cheval (reprise de la silhouette) avec le filet."""
    c.save()
    c.translate(ox, oy)
    c.scale(k, k)
    c.translate(-60, -50)
    c.save()
    C.chemin(c, [(40, 30), (300, 30), (300, 360), (40, 360)], False)
    c.clip()
    dessiner_cheval(c, robe='alezan')
    c.restore()
    cuir = rgb('#3B2416')
    c.set_source_rgb(*cuir)
    c.set_line_width(7)
    # Têtière (derrière les oreilles) et montant jusqu'au mors.
    c.move_to(214, 112)
    c.curve_to(208, 160, 170, 250, 132, 300)
    c.stroke()
    # Frontal (devant les oreilles).
    c.move_to(214, 112)
    c.line_to(170, 136)
    c.stroke()
    # Sous-gorge.
    c.move_to(212, 124)
    c.curve_to(226, 180, 230, 230, 222, 262)
    c.stroke()
    # Muserolle.
    c.move_to(98, 262)
    c.curve_to(120, 280, 148, 290, 176, 296)
    c.stroke()
    # Mors (anneau) et rêne.
    c.set_source_rgb(*rgb('#9DA3A6'))
    c.set_line_width(4)
    c.arc(130, 304, 10, 0, 2 * math.pi)
    c.stroke()
    c.set_source_rgb(*cuir)
    c.set_line_width(6)
    c.move_to(138, 308)
    c.curve_to(190, 330, 250, 330, 300, 320)
    c.stroke()
    c.restore()

    def P(x, y):
        return (ox + (x - 60) * k, oy + (y - 50) * k)
    return {'tetiere': P(206, 118), 'frontal': P(186, 128), 'montant': P(176, 236), 'sous_gorge': P(226, 196),
            'muserolle': P(140, 284), 'mors': P(130, 304), 'renes': P(240, 326)}


def schemas_filet():
    larg, haut = 1000, 720
    s, c = nouvelle(larg, haut)
    titre(c, 'Le filet', larg)
    r = dessiner_tete_filet(c, 200, 80, 2.0)
    legende(c, 'Têtière', r['tetiere'], (720, 120), 'gauche')
    legende(c, 'Frontal', r['frontal'], (200, 160), 'droite')
    legende(c, 'Montant', r['montant'], (720, 330), 'gauche')
    legende(c, 'Sous-gorge', r['sous_gorge'], (720, 230), 'gauche')
    legende(c, 'Muserolle', r['muserolle'], (160, 560), 'droite')
    legende(c, 'Mors', r['mors'], (260, 660), 'droite')
    legende(c, 'Rênes', r['renes'], (720, 600), 'gauche')
    enregistrer('filet-parties', s, larg, haut)
    s, c = nouvelle(700, 680)
    r = dessiner_tete_filet(c, 60, 40, 2.0)
    enregistrer('filet', s, 700, 680, reperes=r)


def main():
    schemas_cheval()
    schemas_robes()
    schemas_pied()
    schemas_allures()
    schemas_obstacles()
    schemas_distances()
    schemas_aplombs()
    schemas_selle()
    schemas_filet()
    import schemas_v12  # noqa: E402
    schemas_v12.G = sys.modules[__name__]  # mêmes outils et même index
    schemas_v12.main()
    (SORTIE / 'schemas.json').write_text(json.dumps(INDEX, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    poids = sum(f.stat().st_size for f in SORTIE.glob('*.png'))
    print(f'{len(INDEX)} schémas, {poids // 1024} Ko au total')


if __name__ == '__main__':
    main()
