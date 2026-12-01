import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Résultat de la comparaison entre la figure dessinée et la figure attendue.
class ResultatDessin {
  const ResultatDessin({
    required this.score,
    required this.ecartMoyen,
    required this.ecartForme,
    required this.reussi,
    required this.conseil,
  });

  /// De 0 à 100.
  final int score;

  /// Écart moyen point à point, dans l'ordre du tracé (mètres) : il tient
  /// compte du point de départ et du sens de parcours.
  final double ecartMoyen;

  /// Écart de forme, sans tenir compte du sens (mètres).
  final double ecartForme;
  final bool reussi;
  final String conseil;
}

/// Seuils (en mètres, dans une carrière de 20 m de large).
const ecartReussi = 2.5;
const ecartNul = 6.0;

/// Rééchantillonne un tracé en [n] points régulièrement espacés.
List<Offset> reechantillonner(List<Offset> trace, int n) {
  if (trace.isEmpty) return const [];
  if (trace.length == 1) return List.filled(n, trace.first);
  final cumul = <double>[0];
  for (var i = 1; i < trace.length; i++) {
    cumul.add(cumul.last + (trace[i] - trace[i - 1]).distance);
  }
  final total = cumul.last;
  if (total == 0) return List.filled(n, trace.first);
  final resultat = <Offset>[];
  var j = 1;
  for (var k = 0; k < n; k++) {
    final cible = total * k / (n - 1);
    while (j < trace.length - 1 && cumul[j] < cible) {
      j++;
    }
    final avant = cumul[j - 1];
    final segment = cumul[j] - avant;
    final t = segment == 0 ? 0.0 : ((cible - avant) / segment).clamp(0.0, 1.0).toDouble();
    resultat.add(Offset.lerp(trace[j - 1], trace[j], t)!);
  }
  return resultat;
}

double longueurDe(List<Offset> trace) {
  var total = 0.0;
  for (var i = 1; i < trace.length; i++) {
    total += (trace[i] - trace[i - 1]).distance;
  }
  return total;
}

double _distanceMinimale(Offset p, List<Offset> nuage) {
  var minimum = double.infinity;
  for (final q in nuage) {
    minimum = math.min(minimum, (p - q).distance);
  }
  return minimum;
}

/// Compare un tracé dessiné à la figure attendue (tous deux en mètres).
///
/// Deux mesures :
/// - l'écart moyen point à point, après rééchantillonnage des deux tracés :
///   il pénalise un mauvais départ, un mauvais sens ou une figure incomplète ;
/// - l'écart de forme (moyenne des distances au plus proche, dans les deux
///   sens) : il dit si la forme est bonne même si l'ordre ne l'est pas.
ResultatDessin comparerDessin(List<Offset> dessin, List<Offset> cible) {
  if (dessin.length < 2 || longueurDe(dessin) < 0.3 * longueurDe(cible)) {
    return const ResultatDessin(
      score: 0,
      ecartMoyen: double.infinity,
      ecartForme: double.infinity,
      reussi: false,
      conseil: 'Le tracé est trop court : dessine la figure en entier, d’un seul trait.',
    );
  }
  const n = 64;
  final a = reechantillonner(dessin, n);
  final b = reechantillonner(cible, n);
  final denseCible = reechantillonner(cible, 256);
  final denseDessin = reechantillonner(dessin, 256);

  var ecartOrdonne = 0.0;
  var versCible = 0.0;
  var versDessin = 0.0;
  for (var i = 0; i < n; i++) {
    ecartOrdonne += (a[i] - b[i]).distance;
    versCible += _distanceMinimale(a[i], denseCible);
    versDessin += _distanceMinimale(b[i], denseDessin);
  }
  ecartOrdonne /= n;
  final ecartForme = (versCible + versDessin) / (2 * n);

  final score = (100 * (1 - (ecartOrdonne - 1) / (ecartNul - 1))).clamp(0, 100).round();
  final reussi = ecartOrdonne <= ecartReussi;

  final String conseil;
  if (reussi) {
    conseil = score >= 85 ? 'Très précis !' : 'Bonne figure.';
  } else if (ecartForme <= ecartReussi) {
    conseil = 'La forme est bonne, mais vérifie le point de départ et le sens (la main).';
  } else if ((dessin.first - cible.first).distance > 4) {
    conseil = 'Pars bien de la lettre indiquée.';
  } else {
    conseil = 'La figure ne correspond pas : regarde le tracé attendu en doré.';
  }
  return ResultatDessin(
    score: score,
    ecartMoyen: ecartOrdonne,
    ecartForme: ecartForme,
    reussi: reussi,
    conseil: conseil,
  );
}
