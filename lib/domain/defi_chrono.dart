import 'dart:math';

import 'question.dart';

/// Défi chrono : 10 questions rapides (choix multiples, vrai ou faux) en
/// temps limité. Il compte comme un quiz du mois ; le meilleur score de
/// chaque Galop est gardé sur le téléphone.
abstract final class DefiChrono {
  static const taille = 10;
  static const duree = Duration(seconds: 100);

  /// Questions rapides à lire et à répondre : pas d'ordre, de schéma à
  /// toucher ni de dessin. Les plus récentes formulations de la période
  /// sont dans [pool].
  static List<Question> tirer(List<Question> pool, {Random? random}) {
    final hasard = random ?? Random();
    final rapides = [
      for (final q in pool)
        if ((q.type == TypeQuestion.qcm || q.type == TypeQuestion.vraiFaux) && q.illustration == null && q.figure == null) q,
    ]..shuffle(hasard);
    return rapides.take(taille).toList();
  }

  /// Points : 10 par bonne réponse, plus 1 par tranche de 5 secondes
  /// restantes (seulement si toutes les questions ont une réponse).
  static int points({required int bonnes, required int secondesRestantes, required bool fini}) =>
      bonnes * 10 + (fini ? secondesRestantes ~/ 5 : 0);
}

/// Meilleur défi chrono d'un Galop.
class RecordChrono {
  const RecordChrono({required this.points, required this.bonnes, required this.le});

  final int points;
  final int bonnes;
  final DateTime le;

  Map<String, dynamic> toJson() => {'points': points, 'bonnes': bonnes, 'le': le.toIso8601String()};

  static RecordChrono? depuisJson(Object? json) {
    if (json is! Map) return null;
    final points = json['points'];
    final bonnes = json['bonnes'];
    final le = DateTime.tryParse('${json['le']}');
    if (points is! int || bonnes is! int || le == null) return null;
    return RecordChrono(points: points, bonnes: bonnes, le: le);
  }
}
