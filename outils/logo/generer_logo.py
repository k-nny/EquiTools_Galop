"""Génère l'icône, le favicon et le logo d'EquiTools Galop.

Piste « rosette » du cahier des charges : le logo EquiTools (tête de cheval
et engrenage) au centre d'une flot de concours dorée, avec ses deux rubans.
Même palette et même police (Montserrat) que les pistes du GPS.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

CHARBON = (0x1D, 0x22, 0x25)
OR = (0xB3, 0x83, 0x28)
OR_FONCE = (0x8F, 0x6A, 0x1D)
OR_CLAIR = (0xD9, 0xB7, 0x80)
IVOIRE = (0xFB, 0xF8, 0xF2)

SRC = Path(sys.argv[1])
SORTIE = Path(sys.argv[2])
POLICE = '/usr/share/fonts/truetype/google-fonts/ofl/montserrat/Montserrat[wght].ttf'
SORTIE.mkdir(parents=True, exist_ok=True)
LOGO = Image.open(SRC / 'logo_equitools.png').convert('RGBA')


def police(taille, graisse):
    f = ImageFont.truetype(POLICE, taille)
    f.set_variation_by_axes([graisse])
    return f


def rosette(taille, rubans=True):
    """Rosette sur fond transparent, dessinée en 4x puis réduite."""
    s = taille * 4
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = s / 2
    cy = s * (0.40 if rubans else 0.5)
    r_ext = s * (0.36 if rubans else 0.48)

    if rubans:
        for sens in (-1, 1):
            # Ruban : bande inclinée, bout fendu en V.
            angle = math.radians(90 + sens * 22)
            longueur = s * 0.50
            largeur = s * 0.15
            ux, uy = math.cos(angle), math.sin(angle)
            px, py = -uy, ux
            x0, y0 = cx + ux * r_ext * 0.3, cy + uy * r_ext * 0.3
            x1, y1 = x0 + ux * longueur, y0 + uy * longueur
            h = largeur / 2
            encoche = largeur * 0.55
            forme = [
                (x0 + px * h, y0 + py * h),
                (x1 + px * h, y1 + py * h),
                (x1 - ux * encoche, y1 - uy * encoche),
                (x1 - px * h, y1 - py * h),
                (x0 - px * h, y0 - py * h),
            ]
            d.polygon(forme, fill=OR_FONCE)
            m = s * 0.012
            interieur = [
                (x0 + px * (h - m), y0 + py * (h - m)),
                (x1 + px * (h - m) - ux * m, y1 + py * (h - m) - uy * m),
                (x1 - ux * (encoche + m * 1.8), y1 - uy * (encoche + m * 1.8)),
                (x1 - px * (h - m) - ux * m, y1 - py * (h - m) - uy * m),
                (x0 - px * (h - m), y0 - py * (h - m)),
            ]
            d.polygon(interieur, fill=CHARBON)

    # Couronne plissée : 28 plis, deux tons d'or.
    plis = 28
    r_creux = r_ext * 0.86
    for k in range(plis):
        a0 = 2 * math.pi * k / plis - math.pi / 2
        a1 = 2 * math.pi * (k + 0.5) / plis - math.pi / 2
        a2 = 2 * math.pi * (k + 1) / plis - math.pi / 2
        pointe = (cx + math.cos(a1) * r_ext, cy + math.sin(a1) * r_ext)
        creux0 = (cx + math.cos(a0) * r_creux, cy + math.sin(a0) * r_creux)
        creux2 = (cx + math.cos(a2) * r_creux, cy + math.sin(a2) * r_creux)
        d.polygon([(cx, cy), creux0, pointe], fill=OR)
        d.polygon([(cx, cy), pointe, creux2], fill=OR_FONCE)

    def disque(r, couleur):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=couleur)

    disque(r_ext * 0.80, CHARBON)
    disque(r_ext * 0.765, OR_CLAIR)
    disque(r_ext * 0.75, CHARBON)
    disque(r_ext * 0.70, IVOIRE)

    cote = int(r_ext * 1.28)
    logo = LOGO.resize((int(cote * LOGO.width / LOGO.height), cote), Image.LANCZOS)
    img.alpha_composite(logo, (int(cx - logo.width / 2), int(cy - logo.height / 2)))
    return img.resize((taille, taille), Image.LANCZOS)


def icone_app(taille, fond, echelle=0.92):
    img = Image.new('RGBA', (taille, taille), fond + (255,))
    r = rosette(int(taille * echelle))
    img.alpha_composite(r, ((taille - r.width) // 2, int((taille - r.height) * 0.62)))
    return img


def logo_horizontal(fond, texte, accent):
    largeur, hauteur = 1600, 640
    img = Image.new('RGBA', (largeur, hauteur), fond + (255,))
    r = rosette(560)
    img.alpha_composite(r, (90, 50))
    d = ImageDraw.Draw(img)
    d.text((700, 200), 'EquiTools', font=police(150, 800), fill=texte)
    d.rectangle([706, 405, 806, 413], fill=accent)
    x = 836
    for lettre in 'GALOP':
        d.text((x, 370), lettre, font=police(76, 600), fill=accent)
        x += police(76, 600).getlength(lettre) + 24
    return img


# Icône d'app (stores, lanceur) : fond ivoire, sans transparence.
icone = icone_app(1024, IVOIRE).convert('RGB')
icone.save(SORTIE / 'icon-1024.png')

# Web : favicon et icônes du manifeste.
web = SORTIE / 'web'
(web / 'icons').mkdir(parents=True, exist_ok=True)
favicon = rosette(256, rubans=False)
favicon.resize((32, 32), Image.LANCZOS).save(web / 'favicon.png')
favicon.save(SORTIE / 'favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)])
for t in (192, 512):
    icone_app(t, IVOIRE).convert('RGB').save(web / 'icons' / f'Icon-{t}.png')
    # Masquable : contenu dans la zone sûre de 80 %.
    icone_app(t, IVOIRE, echelle=0.72).convert('RGB').save(web / 'icons' / f'Icon-maskable-{t}.png')
icone_app(180, IVOIRE).convert('RGB').save(SORTIE / 'apple-touch-icon.png')

# Logo complet, clair et sombre.
logo_horizontal(IVOIRE, CHARBON, OR_FONCE).convert('RGB').save(SORTIE / 'logo-galop-clair.png')
logo_horizontal(CHARBON, IVOIRE, OR_CLAIR).convert('RGB').save(SORTIE / 'logo-galop-sombre.png')
rosette(1024).save(SORTIE / 'rosette-transparente.png')

# Planche de contrôle : icône à plusieurs tailles, favicon agrandi.
planche = Image.new('RGB', (1400, 520), (0xED, 0xE6, 0xD6))
x = 40
for t in (360, 180, 96, 48):
    i = icone_app(t, IVOIRE)
    masque = Image.new('L', (t, t), 0)
    ImageDraw.Draw(masque).rounded_rectangle([0, 0, t - 1, t - 1], radius=int(t * 0.22), fill=255)
    planche.paste(i.convert('RGB'), (x, 80 + (360 - t) // 2), masque)
    x += t + 50
fav = Image.open(web / 'favicon.png').convert('RGBA')
for t, y in ((32, 160), (16, 260)):
    planche.paste(fav.resize((t, t), Image.LANCZOS), (x, y), fav.resize((t, t), Image.LANCZOS))
planche.paste(fav.resize((128, 128), Image.NEAREST), (x + 80, 150), fav.resize((128, 128), Image.NEAREST))
ImageDraw.Draw(planche).text((40, 470), 'Icône 360 / 180 / 96 / 48 px · favicon 32 / 16 px et 32 px agrandi', font=police(26, 600), fill=CHARBON)
planche.save(SORTIE / 'planche-controle.png')
print('ok')
