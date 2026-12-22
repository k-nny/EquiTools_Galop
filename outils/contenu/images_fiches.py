#!/usr/bin/env python3
"""Place les schémas, photos et carrières dans les sources des fiches
(outils/contenu/fiches/galopN.md), à la fin de la section indiquée.

Une ligne d'image déjà présente n'est pas ajoutée deux fois. Ensuite :
    python3 outils/contenu/appliquer_fiches.py
"""
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
SOURCES = RACINE / 'outils' / 'contenu' / 'fiches'

# fiche -> [(intertitre après lequel placer l'image, ligne d'image)]
IMAGES = {
    'g1-fiche-corps': [
        ('## La tête', '[[schema:cheval-parties-g1|Les parties du cheval à connaître au Galop 1.]]'),
        ('## Le corps', '[[photo:profil-gris|Un cheval de profil : repère le garrot, le dos, la croupe et le poitrail.]]'),
        ('## Les membres', '[[photo:wiki-points-fr|Les parties du cheval (schéma de Wikipédia, légendes en français).]]'),
    ],
    'g1-fiche-robes': [
        ('## Les quatre robes de base', '[[photo:robe-alezan|Alezan : corps et crins de la même couleur.]]'),
        ('## Les quatre robes de base', '[[photo:robe-bai|Bai : crins et bas des membres noirs.]]'),
        ('## Les quatre robes de base', '[[photo:robe-noir|Noir : poils et crins noirs.]]'),
        ('## Les quatre robes de base', '[[photo:robe-gris|Gris : poils blancs et noirs mélangés (ici gris pommelé).]]'),
    ],
    'g1-fiche-carriere': [
        ('## La carrière de 20 × 60 (dressage)', '[[carriere:20x60|La carrière de 20 × 60 et toutes ses lettres.]]'),
        ('## La carrière de 20 × 40', '[[carriere:20x40|La carrière de 20 × 40.]]'),
    ],
    'g1-fiche-allures': [
        ('## Marchée ou sautée ?', '[[schema:allures|L’ordre des posers au pas, au trot et au galop.]]'),
    ],
    'g1-fiche-harnachement': [
        ('## Le filet', '[[photo:filet|Un cheval bridé avec un filet.]]'),
        ('## La selle', '[[photo:selle|Une selle sur son tapis : étrier remonté, sangle sous le quartier.]]'),
    ],
    'g2-fiche-robes': [
        ('## Les robes simples, rappel', '[[schema:robe-alezan-brule|Alezan brûlé : un alezan très foncé.]]'),
        ('## Les robes simples, rappel', '[[schema:robe-bai-brun|Bai brun : presque noir, mais extrémités noires et museau plus clair.]]'),
        ('## Les robes « diluées »', '[[photo:robe-isabelle|Isabelle : corps jaune, crins et extrémités noirs.]]'),
        ('## Les robes « diluées »', '[[photo:robe-palomino|Palomino : corps doré, crins clairs.]]'),
        ('## Les robes « diluées »', '[[schema:robe-souris|Souris : gris cendré, extrémités noires, raie de mulet.]]'),
        ('## Les robes à taches', '[[schema:robe-pie-noir|Pie noir.]]'),
        ('## Les robes à taches', '[[photo:robe-pie-alezan|Pie alezan, en photo.]]'),
        ('## Le rouan', '[[schema:robe-rouan|Rouan : poils blancs mêlés à une robe baie, tête foncée.]]'),
    ],
    'g2-fiche-marques': [
        ('## Sur la tête', '[[schema:marque-etoile|Étoile.]]'),
        ('## Sur la tête', '[[schema:marque-liste|Liste.]]'),
        ('## Sur la tête', '[[schema:marque-belle-face|Belle face.]]'),
        ('## Sur les membres', '[[schema:marque-principe|Principe de balzane : sous la couronne.]]'),
        ('## Sur les membres', '[[schema:marque-balzane|Balzane : sous le milieu du canon.]]'),
        ('## Sur les membres', '[[schema:marque-haut-chaussee|Balzane haut-chaussée : au-dessus du milieu du canon.]]'),
    ],
    'g2-fiche-filet': [
        ('## Les parties', '[[schema:filet-parties|Les parties du filet.]]'),
        ('## Les parties', '[[photo:filet|Le filet en place.]]'),
    ],
    'g2-fiche-selle': [
        ('## Les parties', '[[schema:selle-parties|Les parties de la selle.]]'),
        ('## Les parties', '[[photo:selle|Une selle mixte sur son tapis.]]'),
    ],
    'g2-fiche-figures-60': [
        ('## Les lettres, rappel', '[[carriere:20x60|Les lettres de la carrière de 20 × 60.]]'),
    ],
    'g2-fiche-obstacle': [
        ('## L\'abord', '[[schema:obstacle-croix|Une croix : le centre bas guide le cheval au milieu.]]'),
    ],
    'g3-fiche-avant-main': [
        ('## La tête', '[[schema:cheval-parties-g3|L’extérieur du cheval au Galop 3.]]'),
        ('## L\'antérieur, de haut en bas', '[[photo:wiki-points-fr|Coude, avant-bras, genou, canon, boulet, paturon, couronne : le schéma de Wikipédia.]]'),
    ],
    'g3-fiche-arriere-main': [
        ('## L\'arrière-main', '[[schema:cheval-parties-g3|Repère le grasset, la jambe et le jarret.]]'),
    ],
    'g3-fiche-pied': [
        ('## Vu de l\'extérieur', '[[schema:pied-parties|Le pied de profil et vu de dessous.]]'),
    ],
    'g3-fiche-obstacles': [
        ('## Les obstacles droits', '[[schema:obstacles|Les principaux obstacles, de profil.]]'),
        ('## Les obstacles droits', '[[photo:cso-vertical|Un vertical en concours de saut d’obstacles.]]'),
    ],
    'g4-fiche-signalement': [
        ('## Ce que l\'on note', '[[schema:marque-quatre|Liste, trois balzanes et une balzane haut-chaussée au postérieur gauche.]]'),
        ('## Comment décrire précisément', '[[schema:robe-aubere|Aubère : poils blancs mêlés à une robe alezane.]]'),
    ],
    'g5-fiche-distances': [
        ('## Les repères (cheval, galop de parcours)', '[[schema:distances|Distances types entre deux obstacles.]]'),
    ],
    'g6-fiche-combinaisons': [
        ('## Les distances types (cheval)', '[[schema:distances|Une foulée, deux foulées : les distances types.]]'),
    ],
    'g4-fiche-parcours': [
        ('## Reconnaître le parcours', '[[schema:parcours-1-legende|Un parcours vu de dessus : drapeau rouge à droite, blanc à gauche ; le 5 est un double (5a, 5b).]]'),
    ],
    'g5-fiche-mors': [
        ('## Les mors de filet (sans levier)', '[[schema:mors-filet-simple|Filet à simple brisure.]]'),
        ('## Les mors de filet (sans levier)', '[[schema:mors-filet-double|Filet à double brisure.]]'),
        ('## Les mors de filet (sans levier)', '[[schema:mors-filet-aiguilles|Filet à aiguilles.]]'),
        ('## Les mors de filet (sans levier)', '[[schema:mors-baucher|Mors Baucher : petit anneau pour le montant.]]'),
        ('## Les mors à levier', '[[schema:mors-pelham|Pelham : branches, gourmette, deux paires d’anneaux.]]'),
    ],
    'g6-fiche-combinaisons': [
        ('## Les règles', '[[schema:parcours-2|Un parcours avec un triple (4a, 4b, 4c) et un double (8a, 8b).]]'),
    ],
    'g7-fiche-bride': [
        ('## La composition', '[[schema:mors-bride|Mors de bride : branches, gourmette et liberté de langue.]]'),
    ],
    'g6-fiche-races': [
        ('## Les chevaux de sport et de course', '[[photo:race-selle-francais|Un Selle Français, cheval de sport français.]]'),
    ],
    'g6-fiche-cross': [
        ('## Les abords', '[[photo:cross|Un obstacle de cross : buste redressé, regard loin devant.]]'),
    ],
    'g5-fiche-squelette': [
        ('## La colonne vertébrale', '[[photo:squelette|Un squelette de cheval monté : crâne, colonne, côtes, membres.]]'),
        ('## L\'arrière-main', '[[photo:squelette-gravure|Le squelette du cheval, gravure ancienne.]]'),
        ('## La colonne vertébrale', '[[photo:wiki-squelette-chauveau|Le squelette du cheval, planche d’anatomie vétérinaire de Chauveau.]]'),
        ('## L\'avant-main', '[[photo:wiki-squelette-legende|Squelette de cheval (schéma de l’article Wikipédia).]]'),
        ('## Ce que cela change à cheval', '[[photo:ecorche|Un modèle anatomique : les muscles qui recouvrent le squelette (long dorsal, fessiers, abdominaux).]]'),
    ],
    'g6-fiche-tendons': [
        ('## Les tendons de l\'arrière du canon', '[[photo:ecorche|Sur ce modèle, les tendons blancs passent à l’arrière des canons.]]'),
        ('## La tendinite', '[[photo:wiki-auzoux|Modèle d’anatomie du Dr Auzoux (École vétérinaire de Toulouse) : muscles du corps, tendons des membres.]]'),
    ],
    'g7-fiche-aplombs': [
        ('## Vus de profil', '[[schema:aplombs|Aplombs de l’antérieur, de profil et de face.]]'),
    ],
    'g7-fiche-defauts': [
        ('## Vus de face ou de derrière', '[[schema:aplomb-face-panard|Panard : la pince tourne vers l’extérieur.]]'),
        ('## Vus de face ou de derrière', '[[schema:aplomb-face-cagneux|Cagneux : la pince tourne vers l’intérieur.]]'),
        ('## Vus de profil', '[[schema:aplomb-profil-campe|Campé du devant.]]'),
        ('## Vus de profil', '[[schema:aplomb-profil-sous-lui|Sous lui du devant.]]'),
    ],
}


def placer(lignes, fiche, intertitre, image):
    """Indice où insérer : fin de la section [intertitre] de [fiche]."""
    dans_fiche = False
    debut = None
    for i, l in enumerate(lignes):
        if l.startswith('@@ '):
            if debut is not None:
                return i
            dans_fiche = l[3:].split('|')[0].strip() == fiche
        elif dans_fiche and l.strip() == intertitre:
            debut = i
        elif debut is not None and l.startswith('## '):
            return i
    if debut is None:
        raise SystemExit(f'{fiche} : intertitre introuvable « {intertitre} »')
    return len(lignes)


def main():
    ajoutees = 0
    for chemin in sorted(SOURCES.glob('galop*.md')):
        lignes = chemin.read_text(encoding='utf-8').splitlines()
        for fiche, images in IMAGES.items():
            if not any(l.startswith(f'@@ {fiche}') for l in lignes):
                continue
            for intertitre, image in images:
                if image in lignes:
                    continue
                i = placer(lignes, fiche, intertitre, image)
                # Une ligne vide avant l'intertitre suivant.
                while i > 0 and lignes[i - 1].strip() == '':
                    i -= 1
                lignes[i:i] = ['', image]
                ajoutees += 1
        chemin.write_text('\n'.join(lignes) + '\n', encoding='utf-8')
    print(f'{ajoutees} images placées dans les fiches')


if __name__ == '__main__':
    main()
