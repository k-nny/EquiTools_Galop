#!/usr/bin/env python3
"""Version française de « Points of a horse » (Owain Davies, CC BY 3.0,
schéma de l'article Wikipédia sur l'anatomie du cheval) : les légendes
anglaises sont masquées et remplacées par les termes français. Produit
aussi une version sans légendes (traits conservés) pour les quiz.

    python3 outils/photos/legendes_fr.py
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

RACINE = Path(__file__).resolve().parents[2]
PHOTOS = RACINE / 'assets' / 'photos'
POLICE = '/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed.ttf'

# nom : (boîte de la légende anglaise x0, y0, x1, y1 ; alignement ; terme français ; Galop)
LEGENDES = {
    'nuque': ((180, 5, 220, 26), 'centre', 'Nuque', 1),
    'encolure': ((234, 24, 290, 46), 'centre', 'Encolure', 1),
    'front': ((16, 56, 114, 79), 'droite', 'Front', 1),
    'epaule': ((288, 57, 382, 81), 'centre', 'Épaule', 1),
    'garrot': ((396, 34, 477, 56), 'centre', 'Garrot', 1),
    'flanc': ((506, 61, 565, 83), 'centre', 'Flanc', 1),
    'dos': ((389, 95, 439, 117), 'centre', 'Dos', 1),
    'rein': ((455, 95, 499, 117), 'centre', 'Rein', 3),
    'croupe': ((545, 89, 609, 111), 'centre', 'Croupe', 1),
    'hanche': ((656, 82, 774, 105), 'gauche', 'Pointe de la hanche', 3),
    'bout_du_nez': ((6, 119, 80, 141), 'droite', 'Bout du nez', 1),
    'attache_queue': ((691, 127, 744, 150), 'gauche', 'Attache de la queue', 3),
    'barbe': ((64, 206, 185, 229), 'centre', 'Barbe', 3),
    'gorge': ((139, 236, 262, 261), 'centre', 'Gorge', 3),
    'queue': ((705, 234, 744, 256), 'gauche', 'Queue', 1),
    'coude': ((201, 275, 266, 299), 'droite', 'Coude', 3),
    'avant_bras': ((184, 335, 270, 358), 'droite', 'Avant-bras', 3),
    'ventre': ((444, 341, 507, 363), 'centre', 'Ventre', 1),
    'grasset': ((523, 345, 577, 368), 'centre', 'Grasset', 3),
    'jambe': ((715, 317, 785, 340), 'gauche', 'Jambe', 3),
    'jarret': ((728, 367, 780, 390), 'gauche', 'Jarret', 3),
    'chataigne': ((443, 385, 536, 408), 'centre', 'Châtaigne', 3),
    'genou': ((217, 394, 270, 416), 'droite', 'Genou', 3),
    'canon': ((197, 432, 277, 456), 'droite', 'Canon', 3),
    'couronne': ((484, 423, 568, 446), 'centre', 'Couronne', 3),
    'ergot': ((426, 454, 482, 477), 'gauche', 'Ergot', 3),
    'canon_post': ((723, 409, 802, 433), 'gauche', 'Canon', 3),
    'boulet': ((728, 447, 802, 471), 'gauche', 'Boulet', 3),
    'paturon': ((209, 470, 285, 494), 'droite', 'Paturon', 3),
    'paturon_post': ((707, 485, 783, 508), 'gauche', 'Paturon', 3),
    'talon': ((410, 505, 459, 528), 'gauche', 'Talon', 3),
    'sabot': ((479, 491, 532, 514), 'centre', 'Sabot', 1),
}


def main():
    source = Image.open(PHOTOS / 'photo-wiki-points.jpg').convert('RGB')
    police = ImageFont.truetype(POLICE, 17)
    fr = source.copy()
    vierge = source.copy()
    for (x0, y0, x1, y1), alignement, texte, _ in LEGENDES.values():
        for image in (fr, vierge):
            ImageDraw.Draw(image).rectangle((x0 - 3, y0 - 9, x1 + 3, y1 + 1), fill='white')
        d = ImageDraw.Draw(fr)
        largeur = d.textlength(texte, font=police)
        cy = (y0 + y1) / 2
        x = {'gauche': x0, 'droite': x1 - largeur, 'centre': (x0 + x1 - largeur) / 2}[alignement]
        x = max(2, min(x, source.width - largeur - 2))
        d.text((x, cy), texte, font=police, fill=(25, 25, 25), anchor='lm')
    # Le trait du garrot passe sous l'ancienne légende « Back » : on le retrace.
    for image in (fr, vierge):
        ImageDraw.Draw(image).line((414, 59, 363, 124), fill=(40, 40, 40), width=1)
    fr.save(PHOTOS / 'photo-wiki-points-fr.jpg', quality=88)
    vierge.save(PHOTOS / 'photo-wiki-points-vierge.jpg', quality=88)

    credits = json.loads((PHOTOS / 'credits.json').read_text(encoding='utf-8'))
    base = credits['photo-wiki-points']
    for nom, note in (('photo-wiki-points-fr', 'légendes traduites en français'),
                      ('photo-wiki-points-vierge', 'légendes retirées')):
        credits[nom] = {**base, 'retouche': note}
    (PHOTOS / 'credits.json').write_text(json.dumps(dict(sorted(credits.items())), ensure_ascii=False, indent=1) + '\n',
                                         encoding='utf-8')
    print('photo-wiki-points-fr.jpg et photo-wiki-points-vierge.jpg écrits')


if __name__ == '__main__':
    main()
