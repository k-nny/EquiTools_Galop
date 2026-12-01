import 'question.dart';
import 'session_quiz.dart';

/// Un quiz commencé mais pas terminé, gardé sur l'appareil pour être repris
/// à la question suivante. Il a déjà été décompté du quota (à la première
/// réponse) : le reprendre ne coûte pas un nouveau quiz.
class QuizEnCours {
  const QuizEnCours({
    required this.galopId,
    required this.periode,
    required this.questionIds,
    required this.reponses,
    required this.misAJourLe,
  });

  factory QuizEnCours.depuisSession(SessionQuiz session, DateTime le) => QuizEnCours(
        galopId: session.galopId,
        periode: session.periode!,
        questionIds: [for (final q in session.questions) q.id],
        reponses: session.reponses,
        misAJourLe: le,
      );

  final String galopId;

  /// Période de rotation des questions (voir rotation.dart).
  final int periode;
  final List<String> questionIds;
  final Map<int, List<int>> reponses;
  final DateTime misAJourLe;

  int get total => questionIds.length;
  int get repondues => reponses.length;

  /// Recrée la session à partir des questions de la période [periode].
  /// `null` si une question n'existe plus (contenu mis à jour entre-temps).
  SessionQuiz? restaurer(List<Question> questionsDeLaPeriode) {
    final parId = {for (final q in questionsDeLaPeriode) q.id: q};
    final questions = <Question>[];
    for (final id in questionIds) {
      final q = parId[id];
      if (q == null) return null;
      questions.add(q);
    }
    try {
      return SessionQuiz(galopId: galopId, questions: questions, periode: periode, reponses: reponses);
    } on Object {
      return null; // réponses incohérentes : contenu modifié entre-temps
    }
  }

  Map<String, dynamic> toJson() => {
        'galop_id': galopId,
        'periode': periode,
        'questions': questionIds,
        'reponses': {for (final e in reponses.entries) '${e.key}': e.value},
        'mis_a_jour_le': misAJourLe.toIso8601String(),
      };

  factory QuizEnCours.fromJson(Map<String, dynamic> json) => QuizEnCours(
        galopId: json['galop_id'] as String,
        periode: json['periode'] as int,
        questionIds: [for (final id in json['questions'] as List) id as String],
        reponses: {
          for (final e in (json['reponses'] as Map).entries)
            int.parse(e.key as String): [for (final i in e.value as List) i as int],
        },
        misAJourLe: DateTime.parse(json['mis_a_jour_le'] as String),
      );
}
