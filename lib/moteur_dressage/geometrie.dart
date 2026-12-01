// MOTEUR DE FIGURES D'EQUITOOLS DRESSAGE — géométrie copiée telle quelle.
// Source : github.com/k-nny/equitools_dressage, commit f415d71 (19/11/2026),
// fichiers lib/Figures/*.dart et lib/reprise.dart (MvtLigne).
// Seules les fonctions de construction des tracés (buildPath et leurs aides)
// sont reprises ; le rendu (CustomPainter, transitions, couleurs) reste dans
// Dressage. Pour mettre à jour : recopier ces fonctions depuis Dressage,
// sans les modifier, puis relancer test/domain/dessin_test.dart.
//
// Repère Dressage : pixels, x de 0 (côté F-B-M) à w, y de 0 (A) à h.

import 'dart:math' as math;
import 'dart:ui';

import 'lettres.dart';

/// Copie de `Cercle` (lib/Figures/cercle.dart) : construction du tracé.
abstract final class Cercle {
  /// Construit le tracé du cercle (en pixels). Recale le centre si le point
  /// de référence est sur un bord, pour que le cercle reste tangent à la
  /// piste plutôt que de la déborder, et démarre le tracé exactement sur ce
  /// point de contact (utile pour que l'animation du cheval commence bien
  /// sur la lettre).
  ///
  /// [prevLetter], si fourni, donne le point d'où l'on vient : le sens du
  /// cercle (main droite / main gauche) est alors choisi pour prolonger en
  /// douceur la direction d'arrivée, comme pour [DemiCercle]. Sans
  /// [prevLetter], le cercle est tracé dans le sens par défaut (horaire).
  ///
  /// B3 — lettre sur la ligne du milieu (D, L, X, I, G) : comme en dressage
  /// (« en X, cercle à droite de 20 m »), la lettre est SUR le cercle, pas
  /// au centre. Le centre est placé à droite (ou à gauche, [aDroite] =
  /// false) du cavalier, selon la direction d'arrivée depuis [prevLetter]
  /// (par défaut : en direction de C). Le tracé part de la lettre, dans le
  /// prolongement de la direction d'arrivée.
  static Path buildPath(
    Offset center,
    double diameter,
    double w,
    double h, [
    Offset? prevLetter,
    bool? aDroite,
  ]) {
    final diameterPx = diameter / Lettres.width * w;
    final radius = diameterPx / 2;

    double cx = center.dx;
    double cy = center.dy;
    double startAngle = 0;
    double sens = math.pi; // sens par défaut si aucune direction n'est précisée

    if (center.dx == 0) {
      cx = radius;
      startAngle = math.pi; // point de contact à gauche du centre
      if (prevLetter != null) {
        sens = (prevLetter.dy > center.dy) ? math.pi : -math.pi;
      }
    } else if (center.dx == w) {
      cx = center.dx - radius;
      startAngle = 0; // point de contact à droite du centre
      if (prevLetter != null) {
        sens = (prevLetter.dy < center.dy) ? math.pi : -math.pi;
      }
    } else if (center.dy == 0) {
      cy = radius;
      startAngle = -math.pi / 2; // point de contact au-dessus du centre
      if (prevLetter != null) {
        sens = (prevLetter.dx < center.dx) ? math.pi : -math.pi;
      }
    } else if (center.dy == h) {
      cy = center.dy - radius;
      startAngle = math.pi / 2; // point de contact en dessous du centre
      if (prevLetter != null) {
        sens = (prevLetter.dx < center.dx) ? -math.pi : math.pi;
      }
    } else {
      // Ligne du milieu : direction d'arrivée (unitaire).
      var d = const Offset(0, 1); // par défaut : vers C
      if (prevLetter != null) {
        final v = center - prevLetter;
        if (v.distance > 0) d = v / v.distance;
      }
      final droite = aDroite ?? true;
      // Normale à droite du cavalier (repère écran, y vers le bas).
      final n = droite ? Offset(-d.dy, d.dx) : Offset(d.dy, -d.dx);
      cx = center.dx + n.dx * radius;
      cy = center.dy + n.dy * radius;
      startAngle = math.atan2(-n.dy, -n.dx); // la lettre, sur le cercle
      // À droite = sens horaire à l'écran = angle positif.
      sens = droite ? math.pi : -math.pi;
    }

    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);
    // Un balayage de 2π pile est un cas dégénéré pour arcTo (angle de départ
    // = angle d'arrivée modulo 2π) : certains moteurs ne tracent rien. On
    // trace donc le cercle en deux demi-tours (dans le [sens] choisi), ce
    // qui est toujours net et respecte la direction demandée.
    return Path()
      ..arcTo(rect, startAngle, sens, true)
      ..arcTo(rect, startAngle + sens, sens, false);
  }
}

/// Copie de `DemiCercle` (lib/Figures/demi_cercle.dart) : construction du tracé.
abstract final class DemiCercle {
  static Path buildPath(
    Offset prevLetter,
    Offset fromLetter,
    double diameter,
    double w,
    double h,
  ) {
    final diameterPx = diameter / Lettres.width * w;
    final radius = diameterPx / 2;

    // Lettre sur un petit côté (A ou C) : le demi-cercle part du centre du
    // petit côté, dans le sens d'où l'on vient, et rentre dans la carrière
    // (diamètre perpendiculaire au petit côté, bombé sur le côté).
    if (fromLetter.dy == 0 || fromLetter.dy == h) {
      final enHaut = fromLetter.dy == 0;
      final versGauche = prevLetter.dx > fromLetter.dx; // on vient de la droite
      final centre = Offset(
        fromLetter.dx,
        enHaut ? fromLetter.dy + radius : fromLetter.dy - radius,
      );
      final angleDepart = enHaut ? -math.pi / 2 : math.pi / 2;
      // En haut : sens négatif = vers la gauche ; en bas : l'inverse.
      final sensCourt = (enHaut == versGauche) ? -math.pi : math.pi;
      return Path()
        ..arcTo(
          Rect.fromCircle(center: centre, radius: radius),
          angleDepart,
          sensCourt,
          false,
        );
    }

    double radiusSide;
    double startAngle;
    double sens;

    if (fromLetter.dx == w) {
      radiusSide = -radius;
      startAngle = 0;
      sens = (prevLetter.dy > fromLetter.dy) ? -math.pi : math.pi;
    } else {
      radiusSide = radius;
      startAngle = math.pi;
      sens = (prevLetter.dy > fromLetter.dy) ? math.pi : -math.pi;
    }

    final rect = Rect.fromCircle(
      center: Offset(fromLetter.dx + radiusSide, fromLetter.dy),
      radius: radius,
    );

    return Path()..arcTo(rect, startAngle, sens, false);
  }
}

/// Copie de `DemiVolte` (lib/Figures/demi_volte.dart) : construction du tracé.
abstract final class DemiVolte {
  static Path buildPath(
    Offset fromLetter,
    Offset toLetter,
    double diameter,
    double w,
    double h,
  ) {
    final diameterPx = diameter / Lettres.width * w;
    final radius = diameterPx / 2;

    // L'angle de départ ET le sens doivent dépendre du côté du rail : sinon
    // le rail droit produit un demi-cercle miroir (mauvais sens) par rapport
    // au rail gauche pour la même orientation de trajet.
    double radiusSide;
    double startAngle;
    double sensSiVersLeBas; // sens à utiliser si fromLetter.dy < toLetter.dy
    if (fromLetter.dx == w) {
      radiusSide = -radius;
      startAngle = 0;
      sensSiVersLeBas = -math.pi;
    } else {
      radiusSide = radius;
      startAngle = math.pi;
      sensSiVersLeBas = math.pi;
    }
    final sens = (fromLetter.dy < toLetter.dy)
        ? sensSiVersLeBas
        : -sensSiVersLeBas;

    return Path()
      ..arcTo(
        Rect.fromCircle(
          center: Offset(fromLetter.dx + radiusSide, fromLetter.dy),
          radius: radius,
        ),
        startAngle,
        sens,
        false,
      )
      ..lineTo(toLetter.dx, toLetter.dy);
  }
}

/// Copie de `DemiVolteRenversee` (lib/Figures/demi_volte_renversee.dart) : construction du tracé.
abstract final class DemiVolteRenversee {
  /// [fromLetter] et [toLetter] sont tous deux sur la piste (même grand
  /// côté). Le tracé part de [fromLetter] en ligne droite jusqu'au point
  /// diamétralement opposé à [toLetter] (symétrique de la demi-volte
  /// classique), puis rejoint [toLetter] par un demi-cercle.
  static Path buildPath(
    Offset fromLetter,
    Offset toLetter,
    double diameter,
    double w,
    double h,
  ) {
    final diameterPx = diameter / Lettres.width * w;
    final radius = diameterPx / 2;

    // Le sens du demi-cercle dépend du côté de la piste ET du sens du
    // déplacement : après la diagonale, le cheval continue dans la même
    // direction (vers le bas ou vers le haut) puis revient sur la piste.
    // Côté droit (K-V-E-S-H), le cercle est à gauche de la lettre : le sens
    // est donc l'inverse de celui du côté gauche (F-P-B-R-M), sinon le tracé
    // repart en arrière (rebroussement) et arrive dans le mauvais sens.
    double radiusSide;
    double startAngle; // angle de toLetter sur le cercle
    double sensSiVersLeBas; // sens à utiliser si fromLetter.dy < toLetter.dy
    if (toLetter.dx == w) {
      radiusSide = -radius;
      startAngle = 0;
      sensSiVersLeBas = -math.pi;
    } else {
      radiusSide = radius;
      startAngle = math.pi;
      sensSiVersLeBas = math.pi;
    }
    final sens = (fromLetter.dy < toLetter.dy)
        ? sensSiVersLeBas
        : -sensSiVersLeBas;

    final center = Offset(toLetter.dx + radiusSide, toLetter.dy);
    final pAngle = startAngle + math.pi; // point diamétralement opposé à toLetter
    final p = Offset(
      center.dx + radius * math.cos(pAngle),
      center.dy + radius * math.sin(pAngle),
    );

    return Path()
      ..moveTo(fromLetter.dx, fromLetter.dy)
      ..lineTo(p.dx, p.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        pAngle,
        sens,
        false,
      );
  }
}

/// Copie de `Serpentine` (lib/Figures/serpentine.dart) : construction du tracé.
abstract final class Serpentine {
  /// Profondeur par défaut d'une boucle le long du grand côté (mètres).
  static const double profondeurParDefaut = 5;

  /// Nombre de boucles réellement tracé : toujours un nombre ENTIER, au
  /// moins 1 (B37 : 2,5 boucles produisaient 3 boucles hors carrière).
  static int nbBoucles(double nbLoop) => nbLoop.isFinite ? math.max(1, nbLoop.round()) : 1;

  /// Construit le tracé complet de la serpentine (en pixels), indépendamment
  /// du rendu. Réutilisé à la fois pour la peinture statique et pour
  /// l'animation du cheval.
  ///
  /// Serpentine « à toute largeur » (ex. A-C) : l'espace est partagé en
  /// [nbLoop] parts égales ; chaque boucle touche UNE piste, la suivante
  /// l'autre. Chaque boucle = un quart de cercle vers la piste, une ligne
  /// droite LE LONG de la piste si la boucle est plus longue que la carrière
  /// n'est large, puis un quart de cercle vers la ligne du milieu. Entre deux
  /// boucles, le cheval traverse parallèlement au petit côté (doublé).
  ///
  /// Le rayon des quarts de cercle vaut par défaut la moitié de la longueur
  /// d'une boucle, mais jamais plus que la demi-largeur (B2 : avec 2 boucles
  /// sur 60 m, l'ancien rayon de 15 m sortait de la carrière). Exemples en
  /// 20 × 60 : 3 boucles = 3 demi-cercles de 20 m ; 2 boucles = rayon 10 m
  /// et 10 m le long de la piste ; 4 boucles = rayon 7,5 m et un doublé de
  /// 5 m entre deux boucles. [rayonBoucle] (pixels) peut le réduire.
  ///
  /// Serpentine le long d'un grand côté (B35 : départ et arrivée sur la MÊME
  /// piste, ex. K-H) : boucles qui quittent la piste vers l'intérieur jusqu'à
  /// [rayonBoucle] (profondeur, 5 m par défaut) puis y reviennent.
  ///
  /// Le tracé démarre toujours exactement sur [fromLetter] et finit sur
  /// [toLetter]. La PREMIÈRE boucle touche par défaut le grand côté
  /// K-V-E-S-H ; [premiereBoucleInversee] = true pour l'autre côté.
  static Path buildPath(
    Offset fromLetter,
    Offset toLetter,
    double nbLoop,
    double w,
    double h, [
    bool premiereBoucleInversee = false,
    double? rayonBoucle,
  ]) {
    final path = Path()..moveTo(fromLetter.dx, fromLetter.dy);
    final n = nbBoucles(nbLoop);

    final surGrandCote = fromLetter.dx == 0 || fromLetter.dx == w;
    final memeCote = surGrandCote && toLetter.dx == fromLetter.dx;

    // --- Le long d'un grand côté (B35) ---------------------------------
    if (memeCote) {
      final longueur = toLetter.dy - fromLetter.dy;
      if (longueur == 0) {
        path.lineTo(toLetter.dx, toLetter.dy);
        return path;
      }
      final pxParMetre = w / Lettres.width;
      final profondeur = math.min(
        rayonBoucle ?? profondeurParDefaut * pxParMetre,
        w / 2,
      );
      final versInterieur = fromLetter.dx == 0 ? 1.0 : -1.0;
      final pas = longueur / n;
      for (var i = 0; i < n; i++) {
        final y0 = fromLetter.dy + pas * i;
        final y1 = y0 + pas;
        // Courbe douce dont le sommet est à [profondeur] de la piste.
        path.quadraticBezierTo(
          fromLetter.dx + versInterieur * 2 * profondeur,
          (y0 + y1) / 2,
          fromLetter.dx,
          y1,
        );
      }
      return path;
    }

    // --- À toute largeur ------------------------------------------------
    // true = la serpentine progresse le long de la longueur (axe Y),
    // comme la classique "serpentine A-C" ; false = le long de la largeur.
    final bool vertical = !surGrandCote;
    final double largeurPerp = vertical ? w : h;

    final double longueurTotale = vertical
        ? (toLetter.dy - fromLetter.dy).abs()
        : (toLetter.dx - fromLetter.dx).abs();
    if (longueurTotale <= 0) {
      path.lineTo(toLetter.dx, toLetter.dy);
      return path;
    }

    final double signe = vertical
        ? (toLetter.dy >= fromLetter.dy ? 1.0 : -1.0)
        : (toLetter.dx >= fromLetter.dx ? 1.0 : -1.0);

    final double espacement = longueurTotale / n;
    final double radius = math.min(
      math.min(rayonBoucle ?? espacement / 2, espacement / 2),
      largeurPerp / 2,
    );

    // Point à une distance [longueur] de fromLetter le long du parcours, et
    // à une position [perp] perpendiculaire (0 = la piste touchée quand
    // premiereBoucleInversee vaut true, largeurPerp = l'autre piste).
    Offset pointA(double longueur, double perp) {
      return vertical
          ? Offset(perp, fromLetter.dy + signe * longueur)
          : Offset(fromLetter.dx + signe * longueur, perp);
    }

    bool versZero = premiereBoucleInversee;

    for (var i = 0; i < n; i++) {
      final double debutL = espacement * i;
      final double finL = espacement * (i + 1);
      final double piste = versZero ? 0 : largeurPerp;
      final double perp0 = versZero ? radius : largeurPerp - radius;

      // Doublé (traversée parallèle au petit côté) jusqu'au début de boucle.
      final debut = pointA(debutL, perp0);
      path.lineTo(debut.dx, debut.dy);

      // Quart de cercle vers la piste.
      final touche = pointA(debutL + radius, piste);
      _quart(path, pointA(debutL + radius, perp0), debut, touche);

      // Le long de la piste (si la boucle est plus longue que large).
      final quitte = pointA(finL - radius, piste);
      path.lineTo(quitte.dx, quitte.dy);

      // Quart de cercle de retour vers l'intérieur.
      _quart(path, pointA(finL - radius, perp0), quitte, pointA(finL, perp0));

      versZero = !versZero;
    }

    // Doublé final jusqu'à l'arrivée.
    path.lineTo(toLetter.dx, toLetter.dy);

    return path;
  }

  /// Ajoute un quart de cercle de centre [c], de [debut] à [fin], par le
  /// plus court chemin (sens déduit des positions : jamais de sens inversé).
  static void _quart(Path path, Offset c, Offset debut, Offset fin) {
    final r = (debut - c).distance;
    if (r <= 0) {
      path.lineTo(fin.dx, fin.dy);
      return;
    }
    final a0 = math.atan2(debut.dy - c.dy, debut.dx - c.dx);
    var da = math.atan2(fin.dy - c.dy, fin.dx - c.dx) - a0;
    while (da > math.pi) {
      da -= 2 * math.pi;
    }
    while (da <= -math.pi) {
      da += 2 * math.pi;
    }
    path.arcTo(Rect.fromCircle(center: c, radius: r), a0, da, false);
  }

  /// Calcule la valeur de [premiereBoucleInversee] à utiliser pour que la
  /// 1ère boucle touche le côté OPPOSÉ à celui d'où l'on arrive : si on
  /// arrive de K (grand côté K-V-E-S-H), le 1er crochet doit toucher le
  /// côté de F (grand côté F-P-B-R-M), pas celui de K.
  static bool inverseePourArriverDe(
    Offset prevLetter,
    Offset fromLetter,
    Offset toLetter,
    double w,
  ) {
    final bool vertical = !(fromLetter.dx == w || fromLetter.dx == 0);
    return vertical
        ? prevLetter.dx > fromLetter.dx
        : prevLetter.dy > fromLetter.dy;
  }
}

/// Si [a] et [b] sont chacun sur un mur de la carrière (piste) mais des murs
/// différents (un petit côté, un grand côté), renvoie le point du coin par
/// lequel il faut passer pour longer la piste plutôt que couper à travers
/// le coin. Renvoie null si aucun coin n'est concerné : même mur (ligne le
/// long de la piste), murs opposés (vraie diagonale, comme un changement de
/// main), ou l'un des deux points est au centre (X, I, L...).
Offset? coinEntre(Offset a, Offset b, double w, double h) {
  final aVert = a.dx == 0 || a.dx == w;
  final aHoriz = a.dy == 0 || a.dy == h;
  final bVert = b.dx == 0 || b.dx == w;
  final bHoriz = b.dy == 0 || b.dy == h;

  if (aVert && !aHoriz && bHoriz && !bVert) return Offset(a.dx, b.dy);
  if (aHoriz && !aVert && bVert && !bHoriz) return Offset(b.dx, a.dy);
  return null;
}

/// Copie de `MvtLigne.buildPath` (lib/reprise.dart) : points déjà en pixels.
abstract final class Ligne {
  static Path buildPath(List<Offset> pixels, double w, double h) {
    final path = Path()..moveTo(pixels.first.dx, pixels.first.dy);
    for (var i = 1; i < pixels.length; i++) {
      final prev = pixels[i - 1];
      final next = pixels[i];
      final coin = coinEntre(prev, next, w, h);
      if (coin != null) path.lineTo(coin.dx, coin.dy);
      path.lineTo(next.dx, next.dy);
    }
    return path;
  }
}
