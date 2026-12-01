import 'dart:math' as math;
import 'dart:ui' show Offset, Path;

import '../../moteur_dressage/geometrie.dart' as dressage;
import '../../moteur_dressage/lettres.dart' as dressage;
import '../question.dart';

/// Main à laquelle on travaille : l'intérieur de la piste est à gauche
/// (main gauche) ou à droite (main droite) du cavalier.
enum Main { gauche, droite }

/// Une figure de manège, décrite par des lettres de la carrière.
///
/// Les traces viennent du MOTEUR DE FIGURES D'EQUITOOLS DRESSAGE
/// (`lib/moteur_dressage/`, copié sans modification) : chaque figure
/// construit le Path Dressage correspondant, qui est ensuite échantillonné
/// et converti dans le repère de Galop.
///
/// Repère Galop : en mètres, x de 0 (côté K-E-H) à 20 (côté F-B-M), y de 0
/// (C, en haut) à la longueur (A, en bas), comme [TailleCarriere.positions].
/// C'est la carrière de Dressage vue depuis l'autre bout (demi-tour) : les
/// mains restent donc justes.
sealed class FigureReprise {
  const FigureReprise();

  /// Le trace, dans le sens où le cavalier le parcourt.
  List<Offset> points(TailleCarriere taille);

  /// Consigne à afficher : « Dessine… ».
  String get consigne;

  /// Lettre de départ, mise en valeur sur le schéma.
  String get depart;

  /// Lettres utiles pour situer la figure.
  List<String> get reperes => [depart];
}

// ---------------------------------------------------------------------------
// Passerelle avec le moteur Dressage
// ---------------------------------------------------------------------------

/// Échelle utilisée pour construire les traces Dressage (identique sur les
/// deux axes, comme dans `Mouvement.estCompatibleCarriereActuelle`).
const double _pxParMetre = 10;

/// Pas d'échantillonnage du trace, en mètres.
const double _pas = 0.25;

dressage.TailleCarriere _tailleDressage(TailleCarriere taille) =>
    taille == TailleCarriere.c20x40 ? dressage.TailleCarriere.petite : dressage.TailleCarriere.grande;

/// Exécute [construire] avec le moteur Dressage réglé sur la carrière
/// [taille] (w et h en pixels), puis remet le réglage d'origine.
T _avecCarriere<T>(TailleCarriere taille, T Function(double w, double h) construire) {
  final avant = dressage.Lettres.taille;
  dressage.Lettres.taille = _tailleDressage(taille);
  try {
    return construire(_pxParMetre * 20, _pxParMetre * taille.longueur);
  } finally {
    dressage.Lettres.taille = avant;
  }
}

Offset _pixels(String lettre, double w, double h) => dressage.Lettres.letterToPixels(lettre, w, h);

/// Échantillonne un trace Dressage (pixels) et le convertit dans le repère
/// Galop (mètres, carrière tournée d'un demi-tour).
List<Offset> _versGalop(Path trace, TailleCarriere taille) {
  final longueur = taille.longueur;
  final points = <Offset>[];
  for (final morceau in trace.computeMetrics()) {
    if (morceau.length <= 0) continue;
    final n = math.max(1, (morceau.length / (_pas * _pxParMetre)).ceil());
    for (var i = 0; i <= n; i++) {
      final tangente = morceau.getTangentForOffset(morceau.length * i / n);
      if (tangente == null) continue;
      final m = tangente.position / _pxParMetre;
      final p = Offset(20 - m.dx, longueur - m.dy);
      if (points.isEmpty || (points.last - p).distance > 1e-6) points.add(p);
    }
  }
  return points;
}

/// Main à laquelle part un trace qui commence sur la piste : l'intérieur de
/// la carrière est-il à gauche ou à droite du cavalier au départ ?
/// `null` si le départ n'est pas sur la piste (ligne du milieu).
Main? mainAuDepart(List<Offset> points, TailleCarriere taille) {
  if (points.length < 2) return null;
  final depart = points.first;
  const tolerance = 0.01;
  final Offset interieur;
  if (depart.dx.abs() < tolerance) {
    interieur = const Offset(1, 0);
  } else if ((depart.dx - 20).abs() < tolerance) {
    interieur = const Offset(-1, 0);
  } else if (depart.dy.abs() < tolerance) {
    interieur = const Offset(0, 1);
  } else if ((depart.dy - taille.longueur).abs() < tolerance) {
    interieur = const Offset(0, -1);
  } else {
    return null;
  }
  final suivant = points.firstWhere((p) => (p - depart).distance > 0.3, orElse: () => points.last);
  final d = suivant - depart;
  // y vers le bas : la gauche du cavalier est (d.dy, -d.dx).
  final gauche = Offset(d.dy, -d.dx);
  final produit = gauche.dx * interieur.dx + gauche.dy * interieur.dy;
  if (produit.abs() < 1e-9) return null;
  return produit > 0 ? Main.gauche : Main.droite;
}

/// Garde, parmi des variantes d'une même figure, la première qui part à la
/// bonne [main] (le moteur Dressage déduit la main de la lettre d'arrivée
/// ou du sens de la figure).
List<Offset> _aLaMain(Main main, TailleCarriere taille, List<Path Function(double w, double h)> variantes) {
  List<Offset>? premiere;
  for (final variante in variantes) {
    final points = _versGalop(_avecCarriere(taille, variante), taille);
    premiere ??= points;
    if (mainAuDepart(points, taille) == main) return points;
  }
  return premiere!;
}

// ---------------------------------------------------------------------------
// Figures
// ---------------------------------------------------------------------------

/// Lignes droites entre des lettres : diagonale, doubler, ligne du milieu…
/// (`MvtLigne` de Dressage : les coins sont ajoutés automatiquement).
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
  List<Offset> points(TailleCarriere taille) => _versGalop(
        _avecCarriere(
          taille,
          (w, h) => dressage.Ligne.buildPath([for (final l in lettres) _pixels(l, w, h)], w, h),
        ),
        taille,
      );
}

/// Cercle ou volte en une lettre (`Cercle` de Dressage). Sur la piste, il
/// part de la lettre vers l'intérieur ; sur la ligne du milieu, la lettre
/// est SUR le cercle (« en X, cercle à gauche de 20 m »), en venant de A.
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
    final venant = TailleCarriere.lettresDuMilieu.contains(lettre) ? ', en venant de A' : '';
    return 'Dessine $nom en $lettre, à main ${main.name}$venant.';
  }

  @override
  List<Offset> points(TailleCarriere taille) {
    if (TailleCarriere.lettresDuMilieu.contains(lettre)) {
      return _versGalop(
        _avecCarriere(
          taille,
          (w, h) => dressage.Cercle.buildPath(_pixels(lettre, w, h), diametre, w, h, null, main == Main.droite),
        ),
        taille,
      );
    }
    // Sur la piste, Dressage choisit le sens d'après la lettre d'où l'on
    // vient : on essaie les quatre directions d'arrivée possibles.
    return _aLaMain(main, taille, [
      for (final arrivee in const [Offset(0, -1), Offset(0, 1), Offset(-1, 0), Offset(1, 0)])
        (w, h) {
          final c = _pixels(lettre, w, h);
          return dressage.Cercle.buildPath(c, diametre, w, h, c + arrivee * _pxParMetre);
        },
    ]);
  }
}

/// Demi-volte (`DemiVolte` de Dressage : demi-cercle puis oblique) ou
/// demi-volte renversée (`DemiVolteRenversee` : oblique puis demi-cercle),
/// à partir d'une lettre d'un grand côté. Le retour sur la piste se fait à
/// un diamètre de la lettre. Change de main.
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
  List<Offset> points(TailleCarriere taille) => _aLaMain(main, taille, [
        for (final sens in const [-1.0, 1.0])
          (w, h) {
            final de = _pixels(lettre, w, h);
            final retour = Offset(de.dx, (de.dy + sens * diametre * _pxParMetre).clamp(0.0, h).toDouble());
            return renversee
                ? dressage.DemiVolteRenversee.buildPath(de, retour, diametre, w, h)
                : dressage.DemiVolte.buildPath(de, retour, diametre, w, h);
          },
      ]);
}

/// Serpentine de [boucles] boucles d'un petit côté à l'autre
/// (`Serpentine` de Dressage, « à toute largeur »).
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
  List<Offset> points(TailleCarriere taille) => _aLaMain(main, taille, [
        for (final inversee in const [false, true])
          (w, h) => dressage.Serpentine.buildPath(
                _pixels(depart, w, h),
                _pixels(depuisA ? 'C' : 'A', w, h),
                boucles.toDouble(),
                w,
                h,
                inversee,
              ),
      ]);
}
