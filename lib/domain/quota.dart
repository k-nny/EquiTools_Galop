import 'dart:math' as math;

import 'fiche.dart';
import 'offre.dart';

/// Un quiz mené jusqu'au bout. Un quiz abandonné n'est jamais enregistré,
/// donc ne consomme pas de quota.
class QuizTermine {
  const QuizTermine({
    required this.galopId,
    required this.termineLe,
    required this.bonnes,
    required this.total,
  });

  final String galopId;
  final DateTime termineLe;
  final int bonnes;
  final int total;

  double get noteSur20 => total == 0 ? 0 : bonnes * 20 / total;
}

/// Règles de quota : par Galop et par mois calendaire,
/// remise à zéro le 1er de chaque mois.
abstract final class Quota {
  static int quizUtilises(
    String galopId,
    DateTime maintenant,
    Iterable<QuizTermine> historique,
  ) {
    return historique
        .where((q) =>
            q.galopId == galopId &&
            q.termineLe.year == maintenant.year &&
            q.termineLe.month == maintenant.month)
        .length;
  }

  /// Nombre de quiz encore possibles ce mois-ci ; `null` si illimité.
  static int? quizRestants(
    NiveauOffre offre,
    String galopId,
    DateTime maintenant,
    Iterable<QuizTermine> historique,
  ) {
    final limite = offre.quizParGalopParMois;
    if (limite == null) return null;
    return math.max(0, limite - quizUtilises(galopId, maintenant, historique));
  }

  static bool peutLancerQuiz(
    NiveauOffre offre,
    String galopId,
    DateTime maintenant,
    Iterable<QuizTermine> historique,
  ) {
    final restants = quizRestants(offre, galopId, maintenant, historique);
    return restants == null || restants > 0;
  }

  static bool ficheAccessible(NiveauOffre offre, Fiche fiche) {
    final limite = offre.fichesParGalop;
    return limite == null || fiche.rang <= limite;
  }
}
