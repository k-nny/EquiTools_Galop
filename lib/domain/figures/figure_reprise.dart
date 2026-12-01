import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../question.dart';

/// Main à laquelle on travaille : l'intérieur de la piste est à gauche
/// (main gauche) ou à droite (main droite) du cavalier.
enum Main { gauche, droite }

/// Une figure de manège, décrite par des lettres de la carrière.
///
/// MOTEUR PROVISOIRE : cette géométrie simplifiée sert en attendant le
/// moteur de figures d'EquiTools Dressage (Carriere, classes de figures,
/// PathMetric). Il suffira d'écrire, pour chaque figure, une implémentation
/// de [points] qui échantillonne le Path du moteur Dressage : la comparaison
/// et l'écran de dessin ne changent pas.
///
/// Repère : en mètres, x de 0 (gauche) à 20, y de 0 (C, en haut) à la
/// longueur (A, en bas), comme [TailleCarriere.positions].
sealed class FigureReprise {
  const FigureReprise();

  /// Le tracé, dans le sens où le cavalier le parcourt.
  List<Offset> points(TailleCarriere taille);

  /// Consigne à afficher : « Dessine… ».
  String get consigne;

  /// Lettre de départ, mise en valeur sur le schéma.
  String get depart;

  /// Lettres utiles pour situer la figure.
  List<String> get reperes => [depart];
}

Offset positionDe(String lettre, TailleCarriere taille) {
  final p = taille.positions[lettre];
  if (p == null) throw ArgumentError('Lettre $lettre absente d’une carrière ${taille.code}');
  return Offset(p.x, p.y);
}

/// Sens de déplacement le long d'un grand côté : +1 vers A (bas), -1 vers C.
/// Côté droit (x = 20) : à main gauche, on remonte vers C. Côté gauche
/// (x = 0) : à main gauche, on descend vers A.
double _sensSurLeGrandCote(Offset lettre, Main main) {
  final droite = lettre.dx >= 10;
  final versC = droite == (main == Main.gauche);
  return versC ? -1 : 1;
}

/// Normale vers l'intérieur de la carrière depuis un grand côté.
Offset _versLInterieur(Offset lettre) => lettre.dx >= 10 ? const Offset(-1, 0) : const Offset(1, 0);

List<Offset> _arc(Offset centre, double rayon, double depart, double balayage, {int pas = 48}) => [
      for (var i = 0; i <= pas; i++)
        centre + Offset(math.cos(depart + balayage * i / pas), math.sin(depart + balayage * i / pas)) * rayon,
    ];

/// Lignes droites entre des lettres : diagonale, doubler, ligne du milieu…
class LigneLettres extends FigureReprise {
  const LigneLettres(this.lettres, this.consigne);

  final List<String> lettres;

  @override
  final String consigne;

  @override
  String get depart => lettres.first;

  @override
  List<String> get reperes => [lettres.first, lettres.last];

  @override
  List<Offset> points(TailleCarriere taille) {
    final sommets = [for (final l in lettres) positionDe(l, taille)];
    final resultat = <Offset>[];
    for (var i = 0; i < sommets.length - 1; i++) {
      for (var k = 0; k < 24; k++) {
        resultat.add(Offset.lerp(sommets[i], sommets[i + 1], k / 24)!);
      }
    }
    resultat.add(sommets.last);
    return resultat;
  }
}

/// Cercle ou volte, commencé à une lettre. Sur un petit côté ou un grand
/// côté, le cercle part de la lettre vers l'intérieur ; sur la ligne du
/// milieu, il est centré sur la lettre.
class Cercle extends FigureReprise {
  const Cercle({required this.lettre, required this.diametre, required this.main});

  final String lettre;
  final double diametre;
  final Main main;

  @override
  String get depart => lettre;

  @override
  String get consigne {
    final nom = diametre >= 20 ? 'un cercle de 20 m' : 'une volte de ${diametre.round()} m';
    return 'Dessine $nom en $lettre, à main ${main.name}.';
  }

  @override
  List<Offset> points(TailleCarriere taille) {
    final p = positionDe(lettre, taille);
    final r = diametre / 2;
    final Offset centre;
    final Offset debut;
    if (TailleCarriere.lettresDuMilieu.contains(lettre)) {
      centre = p;
      debut = p + Offset(0, r); // on entre sur le cercle côté A
    } else if (lettre == 'A' || lettre == 'C') {
      centre = p + Offset(0, lettre == 'A' ? -r : r);
      debut = p;
    } else {
      centre = p + _versLInterieur(p) * r;
      debut = p;
    }
    // y vers le bas : à main gauche, on tourne dans le sens des angles décroissants.
    final sens = main == Main.gauche ? -1.0 : 1.0;
    final angle = math.atan2(debut.dy - centre.dy, debut.dx - centre.dx);
    return _arc(centre, r, angle, sens * 2 * math.pi, pas: 72);
  }
}

/// Demi-volte (demi-cercle puis oblique) ou demi-volte renversée (oblique
/// puis demi-cercle), à partir d'une lettre d'un grand côté. Change de main.
class DemiVolte extends FigureReprise {
  const DemiVolte({
    required this.lettre,
    required this.diametre,
    required this.main,
    this.renversee = false,
  });

  final String lettre;
  final double diametre;
  final Main main;
  final bool renversee;

  @override
  String get depart => lettre;

  @override
  String get consigne => renversee
      ? 'Dessine une demi-volte renversée de ${diametre.round()} m à partir de $lettre, à main ${main.name}.'
      : 'Dessine une demi-volte de ${diametre.round()} m en $lettre, à main ${main.name}.';

  @override
  List<Offset> points(TailleCarriere taille) {
    final p = positionDe(lettre, taille);
    final r = diametre / 2;
    final t = Offset(0, _sensSurLeGrandCote(p, main)); // sens de marche
    final n = _versLInterieur(p);
    final longueur = taille.longueur;
    double borne(double y) => y.clamp(0.0, longueur).toDouble();

    if (!renversee) {
      // Demi-cercle vers l'intérieur, puis oblique qui rejoint la piste
      // environ un diamètre en arrière du point de départ.
      final centre = p + n * r;
      final demiCercle = [
        for (var i = 0; i <= 36; i++)
          centre + (n * -math.cos(math.pi * i / 36) + t * math.sin(math.pi * i / 36)) * r,
      ];
      final fin = Offset(p.dx, borne(p.dy - t.dy * diametre));
      return [...demiCercle, ...LigneLettresSegment(demiCercle.last, fin).points()];
    }
    // Renversée : oblique vers l'intérieur et vers l'avant, puis demi-cercle
    // qui revient sur la piste.
    final sommet = Offset(p.dx + n.dx * diametre, borne(p.dy + t.dy * diametre));
    final oblique = LigneLettresSegment(p, sommet).points();
    final centre = sommet - n * r;
    final demiCercle = [
      for (var i = 0; i <= 36; i++)
        centre + (n * math.cos(math.pi * i / 36) + t * math.sin(math.pi * i / 36)) * r,
    ];
    return [p, ...oblique, ...demiCercle];
  }
}

/// Segment entre deux points, échantillonné.
class LigneLettresSegment {
  const LigneLettresSegment(this.a, this.b);

  final Offset a;
  final Offset b;

  List<Offset> points({int pas = 24}) => [for (var k = 1; k <= pas; k++) Offset.lerp(a, b, k / pas)!];
}

/// Serpentine de [boucles] boucles touchant les grands côtés, de A vers C
/// (ou de C vers A). Approximation sinusoïdale en attendant le moteur Dressage.
class Serpentine extends FigureReprise {
  const Serpentine({required this.boucles, required this.depuisA, required this.main});

  final int boucles;
  final bool depuisA;
  final Main main;

  @override
  String get depart => depuisA ? 'A' : 'C';

  @override
  List<String> get reperes => ['A', 'C'];

  @override
  String get consigne =>
      'Dessine une serpentine de $boucles boucles, de $depart à ${depuisA ? 'C' : 'A'}, en commençant à main ${main.name}.';

  @override
  List<Offset> points(TailleCarriere taille) {
    final longueur = taille.longueur;
    // En partant de A à main gauche, la première boucle va vers la droite
    // (x = 20) ; de C à main gauche, vers la gauche.
    final premiereVersLaDroite = depuisA == (main == Main.gauche);
    final signe = premiereVersLaDroite ? 1.0 : -1.0;
    const pas = 40;
    return [
      for (var i = 0; i <= boucles * pas; i++)
        () {
          final s = i / (boucles * pas); // 0 → 1 le long de la figure
          final boucle = math.min((s * boucles).floor(), boucles - 1);
          final u = s * boucles - boucle;
          final cote = signe * (boucle.isEven ? 1 : -1);
          final x = 10 + 10 * cote * math.sin(math.pi * u);
          final y = depuisA ? longueur * (1 - s) : longueur * s;
          return Offset(x, y);
        }(),
    ];
  }
}
