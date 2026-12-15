import 'question.dart';
import 'session_quiz.dart';

/// Un quiz commencé mais pas terminé, à reprendre à la question suivante sur
/// n'importe quel appareil connecté au compte. Il est gardé dans Firestore
/// (profils/{uid}/enCours/{galopId}) : créé par le serveur quand le quiz est
/// décompté, complété par l'app à chaque réponse. Le reprendre ne coûte pas
/// un nouveau quiz.
class QuizEnCours {
  const QuizEnCours({
    required this.galopId,
    required this.periode,
    required this.questionIds,
    required this.reponses,
    required this.misAJourLe,
    this.estExamen = false,
  });

  factory QuizEnCours.depuisSession(SessionQuiz session, DateTime le) => QuizEnCours(
        galopId: session.galopId,
        periode: session.periode!,
        questionIds: [for (final q in session.questions) q.id],
        reponses: session.reponses,
        misAJourLe: le,
        estExamen: session.estExamen,
      );

  final String galopId;

  /// Période de rotation des questions (voir rotation.dart).
  final int periode;
  final List<String> questionIds;
  final Map<int, List<int>> reponses;
  final DateTime misAJourLe;

  /// Examen blanc (corrigé à la fin) plutôt que quiz classique.
  final bool estExamen;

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
      return SessionQuiz(
        galopId: galopId,
        questions: questions,
        periode: periode,
        reponses: reponses,
        estExamen: estExamen,
      );
    } on Object {
      return null; // réponses incohérentes : contenu modifié entre-temps
    }
  }

  /// Champs écrits par l'app à chaque réponse (les seuls qu'elle peut
  /// modifier, d'après les règles Firestore).
  Map<String, dynamic> champsReponses() => {
        'reponses': {for (final e in reponses.entries) '${e.key}': e.value},
        'misAJourLe': misAJourLe.toUtc().toIso8601String(),
      };

  /// Document Firestore complet (créé par le serveur).
  Map<String, dynamic> toJson() => {
        'galopId': galopId,
        'periode': periode,
        'questions': questionIds,
        if (estExamen) 'examen': true,
        ...champsReponses(),
      };

  factory QuizEnCours.fromJson(Map<String, dynamic> json) => QuizEnCours(
        galopId: json['galopId'] as String,
        periode: (json['periode'] as num).toInt(),
        questionIds: [for (final id in json['questions'] as List) id as String],
        reponses: {
          for (final e in ((json['reponses'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): [for (final i in e.value as List) (i as num).toInt()],
        },
        misAJourLe: DateTime.tryParse('${json['misAJourLe']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
        estExamen: json['examen'] == true,
      );

  /// Lecture tolérante : `null` si le document est illisible.
  static QuizEnCours? lire(Map<String, dynamic> json) {
    try {
      return QuizEnCours.fromJson(json);
    } on Object {
      return null;
    }
  }
}
