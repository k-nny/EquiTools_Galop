"""Schémas ajoutés en v12 : parcours d'obstacles vus de dessus et mors.

Appelé par generer_schemas.py (mêmes outils de dessin, même index).
"""
import math

import cairocffi as cairo

G = None  # module generer_schemas, fourni par lui au lancement

def _rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


ROUGE = _rgb('#C8322B')
BLANC = (1, 1, 1)
SABLE = _rgb('#EFE3C8')
METAL = _rgb('#9AA3A8')
METAL_FONCE = _rgb('#5D666B')


# ---------------------------------------------------------------------------
# Parcours d'obstacles (vue de dessus)
# ---------------------------------------------------------------------------

def drapeau(c, x, y, couleur):
    c.rectangle(x - 9, y - 9, 18, 18)
    c.set_source_rgb(*couleur)
    c.fill_preserve()
    c.set_source_rgb(*G.CHARBON)
    c.set_line_width(2)
    c.stroke()


def obstacle_dessus(c, x, y, angle, largeur=110, plans=1, numero=None, cote_numero=1):
    """Obstacle sauté dans la direction [angle] (degrés, 0 = vers la droite,
    90 = vers le bas). Drapeau rouge à droite du cavalier, blanc à gauche."""
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    rx, ry = -dy, dx  # droite du cavalier (axe y vers le bas)
    for p in range(plans):
        off = (p - (plans - 1) / 2) * 16
        cx, cy = x + dx * off, y + dy * off
        c.set_line_width(9)
        c.set_source_rgb(*G.CHARBON)
        c.move_to(cx - rx * largeur / 2, cy - ry * largeur / 2)
        c.line_to(cx + rx * largeur / 2, cy + ry * largeur / 2)
        c.stroke()
        c.set_line_width(5)
        c.set_source_rgb(*G.OR)
        c.move_to(cx - rx * largeur / 2, cy - ry * largeur / 2)
        c.line_to(cx + rx * largeur / 2, cy + ry * largeur / 2)
        c.stroke()
    bout = largeur / 2 + 14
    drapeau(c, x + rx * bout, y + ry * bout, ROUGE)
    drapeau(c, x - rx * bout, y - ry * bout, BLANC)
    if numero:
        nx, ny = x - dx * 40 + rx * (bout + 8) * 0, y - dy * 40
        # Le numéro est placé côté abord, décalé vers le drapeau blanc.
        nx, ny = x - dx * 42 - rx * 34 * cote_numero, y - dy * 42 - ry * 34 * cote_numero
        c.arc(nx, ny, 19, 0, 2 * math.pi)
        c.set_source_rgb(*BLANC)
        c.fill_preserve()
        c.set_source_rgb(*G.CHARBON)
        c.set_line_width(2)
        c.stroke()
        G.texte(c, numero, nx, ny + 7, taille=19 if len(numero) < 2 else 16, aligne='centre', halo=False)


def ligne_depart(c, x, y, angle, largeur=150):
    """Ligne de départ ou d'arrivée : deux drapeaux (rouge à droite) et un
    pointillé au sol."""
    a = math.radians(angle)
    rx, ry = -math.sin(a), math.cos(a)
    c.set_source_rgb(*G.CHARBON)
    c.set_line_width(2)
    c.set_dash([8, 6])
    c.move_to(x - rx * largeur / 2, y - ry * largeur / 2)
    c.line_to(x + rx * largeur / 2, y + ry * largeur / 2)
    c.stroke()
    c.set_dash([])
    drapeau(c, x + rx * largeur / 2, y + ry * largeur / 2, ROUGE)
    drapeau(c, x - rx * largeur / 2, y - ry * largeur / 2, BLANC)


def terrain(c, l, h):
    c.rectangle(30, 70, l - 60, h - 100)
    c.set_source_rgb(*SABLE)
    c.fill_preserve()
    c.set_source_rgb(*G.CHARBON)
    c.set_line_width(4)
    c.stroke()


# Parcours 1 (Galop 4) : 7 numéros, un double au 5.
PARCOURS_1 = {
    'depart': (130, 560, -90),
    'obstacles': [
        ('1', 130, 400, -90, 1, 1), ('2', 420, 170, 0, 2, 1), ('3', 720, 170, 0, 1, 1),
        ('4', 860, 420, 90, 2, -1), ('5a', 700, 600, 180, 1, -1), ('5b', 580, 600, 180, 2, -1),
        ('6', 400, 400, -45, 1, 1), ('7', 720, 370, 0, 3, 1),
    ],
    'arrivee': (880, 280, -60),
}

# Parcours 2 (Galop 6) : 9 numéros, un triple au 4, un double au 8.
PARCOURS_2 = {
    'depart': (900, 610, 180),
    'obstacles': [
        ('1', 700, 610, 180, 1, -1), ('2', 340, 600, 200, 2, -1), ('3', 120, 360, -90, 1, 1),
        ('4a', 330, 170, 0, 1, 1), ('4b', 440, 170, 0, 2, 1), ('4c', 560, 170, 0, 1, 1),
        ('5', 900, 330, 90, 2, -1), ('6', 620, 420, 200, 3, -1), ('7', 330, 420, -160, 1, 1),
        ('8a', 180, 560, 120, 1, 1), ('8b', 120, 640, 120, 2, 1), ('9', 520, 330, -20, 1, 1),
    ],
    'arrivee': (720, 240, -20),
}


def dessiner_parcours(nom, parcours, legende=False):
    l, h = 1000, 760
    s, c = G.nouvelle(l, h)
    G.titre(c, 'Parcours d’obstacles vu de dessus' if legende else 'Parcours vu de dessus', l)
    terrain(c, l, h)
    x, y, a = parcours['depart']
    ligne_depart(c, x, y, a)
    reperes = {'depart': (x, y)}
    for numero, ox, oy, ang, plans, cote in parcours['obstacles']:
        obstacle_dessus(c, ox, oy, ang, plans=plans, numero=numero, cote_numero=cote)
        reperes[f'o{numero}'] = (ox, oy)
    x, y, a = parcours['arrivee']
    ligne_depart(c, x, y, a)
    reperes['arrivee'] = (x, y)
    if legende:
        G.texte(c, 'Départ', parcours['depart'][0] + 100, parcours['depart'][1] + 8, taille=19)
        G.texte(c, 'Arrivée', parcours['arrivee'][0] + 40, parcours['arrivee'][1] - 30, taille=19)
        drapeau(c, 60, h - 14, ROUGE)
        G.texte(c, 'à droite du cavalier', 78, h - 6, taille=17, gras=False)
        drapeau(c, 330, h - 14, BLANC)
        G.texte(c, 'à gauche du cavalier', 348, h - 6, taille=17, gras=False)
    G.enregistrer(nom, s, l, h, reperes)


def schemas_parcours():
    dessiner_parcours('parcours-1', PARCOURS_1)
    dessiner_parcours('parcours-1-legende', PARCOURS_1, legende=True)
    dessiner_parcours('parcours-2', PARCOURS_2)


# ---------------------------------------------------------------------------
# Mors
# ---------------------------------------------------------------------------

def anneau(c, x, y, r=58, ep=12):
    c.set_line_width(ep + 4)
    c.set_source_rgb(*METAL_FONCE)
    c.arc(x, y, r, 0, 2 * math.pi)
    c.stroke()
    c.set_line_width(ep)
    c.set_source_rgb(*METAL)
    c.arc(x, y, r, 0, 2 * math.pi)
    c.stroke()


def trait_metal(c, points, ep=22):
    for largeur, couleur in ((ep + 4, METAL_FONCE), (ep, METAL)):
        c.set_line_width(largeur)
        c.set_source_rgb(*couleur)
        c.move_to(*points[0])
        for p in points[1:]:
            c.line_to(*p)
        c.stroke()


def canon_brise(c, x1, x2, y, brisures=1):
    milieu = (x1 + x2) / 2
    if brisures == 1:
        trait_metal(c, [(x1, y), (milieu - 14, y + 18)])
        trait_metal(c, [(milieu + 14, y + 18), (x2, y)])
        c.set_line_width(7)
        c.set_source_rgb(*METAL_FONCE)
        c.arc(milieu - 10, y + 18, 13, 0, 2 * math.pi)
        c.stroke()
        c.arc(milieu + 10, y + 18, 13, 0, 2 * math.pi)
        c.stroke()
    else:
        trait_metal(c, [(x1, y), (milieu - 40, y + 14)])
        trait_metal(c, [(milieu + 40, y + 14), (x2, y)])
        c.rectangle(milieu - 32, y + 4, 64, 22)
        c.set_source_rgb(*METAL)
        c.fill_preserve()
        c.set_source_rgb(*METAL_FONCE)
        c.set_line_width(4)
        c.stroke()


def gourmette(c, x1, x2, y):
    c.set_line_width(4)
    c.set_source_rgb(*METAL_FONCE)
    n = 14
    for i in range(n):
        x = x1 + (x2 - x1) * (i + 0.5) / n
        yy = y + 30 * math.sin(math.pi * (i + 0.5) / n)
        c.save()
        c.translate(x, yy)
        c.scale(1.6, 1)
        c.arc(0, 0, 9, 0, 2 * math.pi)
        c.restore()
        c.stroke()


def branche(c, x, haut, bas):
    trait_metal(c, [(x, haut), (x + 8, (haut + bas) / 2), (x, bas)], ep=16)


def mors(nom, sorte, titre_mors=None):
    l, h = 900, 420
    s, c = G.nouvelle(l, h)
    if titre_mors:
        G.titre(c, titre_mors, l)
    y = 210
    xg, xd = 200, 700
    if sorte in ('filet-simple', 'filet-double', 'filet-aiguilles'):
        canon_brise(c, xg, xd, y, brisures=2 if sorte == 'filet-double' else 1)
        anneau(c, xg - 50, y)
        anneau(c, xd + 50, y)
        if sorte == 'filet-aiguilles':
            for x in (xg - 50 + 52, xd + 50 - 52):
                trait_metal(c, [(x, y - 120), (x, y + 120)], ep=14)
    elif sorte == 'baucher':
        canon_brise(c, xg, xd, y)
        for x, sens in ((xg, -1), (xd, 1)):
            trait_metal(c, [(x, y - 70), (x, y + 10)], ep=16)
            c.set_line_width(10)
            c.set_source_rgb(*METAL_FONCE)
            c.arc(x, y - 92, 22, 0, 2 * math.pi)
            c.stroke()
            anneau(c, x + sens * 56, y + 6, r=52)
    elif sorte in ('pelham', 'bride'):
        if sorte == 'bride':
            # Canon avec liberté de langue.
            trait_metal(c, [(xg, y), (390, y), (410, y - 40), (490, y - 40), (510, y), (xd, y)])
        else:
            trait_metal(c, [(xg, y), (450, y + 10), (xd, y)])
        for x in (xg, xd):
            branche(c, x, y - 80, y + 150)
            c.set_line_width(9)
            c.set_source_rgb(*METAL_FONCE)
            c.arc(x, y - 100, 22, 0, 2 * math.pi)  # œil de la branche (montant)
            c.stroke()
            c.arc(x, y + 172, 22, 0, 2 * math.pi)  # anneau de rêne
            c.stroke()
            if sorte == 'pelham':
                anneau(c, x + (-38 if x == xg else 38), y + 4, r=30, ep=9)  # rêne de filet
        gourmette(c, xg, xd, y - 80)
    G.enregistrer(nom, s, l, h)


def schemas_mors():
    mors('mors-filet-simple', 'filet-simple')
    mors('mors-filet-double', 'filet-double')
    mors('mors-filet-aiguilles', 'filet-aiguilles')
    mors('mors-baucher', 'baucher')
    mors('mors-pelham', 'pelham')
    mors('mors-bride', 'bride')


def main():
    schemas_parcours()
    schemas_mors()
