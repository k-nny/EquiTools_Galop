import 'dart:math';

import 'progression.dart';
import 'question.dart';
import 'quota.dart';

/// Un quiz en cours : questions tirées, réponses données une seule fois.
class SessionQuiz {
  SessionQuiz({
    required this.galopId,
    required List<Question> questions,
    this.estRevision = false,
  }) : questions = List.unmodifiable(questions);

  /// Session de révision espacée : elle ne compte pas comme un quiz et ne
  /// consomme donc pas de quota.
  final bool estRevision;

  /// Taille d'un quiz : 20 questions notées sur 20 (proposition du cahier
  /// des charges, à valider).
  static const tailleParDefaut = 20;

  /// Tire un quiz qui se renouvelle d'une fois sur l'autre : d'abord les
  /// questions jamais vues (dans un ordre aléatoire), puis celles vues il y
  /// a le plus longtemps. [vues] associe un identifiant de question à la
  /// dernière fois où elle a été posée.
  factory SessionQuiz.tirer({
    required String galopId,
    required List<Question> pool,
    Map<String, DateTime> vues = const {},
    int taille = tailleParDefaut,
    Random? random,
  }) {
    final hasard = random ?? Random();
    final jamaisVues = [for (final q in pool) if (!vues.containsKey(q.id)) q]..shuffle(hasard);
    final dejaVues = [for (final q in pool) if (vues.containsKey(q.id)) q]
      ..shuffle(hasard)
      ..sort((a, b) => vues[a.id]!.compareTo(vues[b.id]!));
    final choisies = [...jamaisVues, ...dejaVues].take(taille).toList()..shuffle(hasard);
    return SessionQuiz(galopId: galopId, questions: choisies);
  }

  final String galopId;
  final List<Question> questions;
  final Map<int, List<int>> _reponses = {};

  int get nombreRepondues => _reponses.length;

  bool get estTerminee => questions.isNotEmpty && _reponses.length == questions.length;

  bool estRepondue(int index) => _reponses.containsKey(index);

  List<int>? reponseA(int index) => _reponses[index];

  bool? estCorrecte(int index) {
    final reponse = _reponses[index];
    return reponse == null ? null : questions[index].estCorrecte(reponse);
  }

  /// Enregistre la réponse à la question [index]. On ne peut pas changer
  /// d'avis : la correction s'affiche aussitôt.
  void repondre(int index, List<int> reponse) {
    RangeError.checkValidIndex(index, questions, 'index');
    if (_reponses.containsKey(index)) {
      throw StateError('La question $index a déjà une réponse');
    }
    _reponses[index] = List.unmodifiable(reponse);
  }

  int get bonnes {
    var total = 0;
    for (final entree in _reponses.entries) {
      if (questions[entree.key].estCorrecte(entree.value)) total++;
    }
    return total;
  }

  double get noteSur20 => questions.isEmpty ? 0 : bonnes * 20 / questions.length;

  QuizTermine resultat(DateTime termineLe) {
    if (!estTerminee) throw StateError("Le quiz n'est pas terminé");
    return QuizTermine(
      galopId: galopId,
      termineLe: termineLe,
      bonnes: bonnes,
      total: questions.length,
    );
  }

  List<ReponseDonnee> reponsesDonnees(DateTime le) => [
        for (final entree in _reponses.entries)
          ReponseDonnee(
            questionId: questions[entree.key].id,
            galopId: galopId,
            domaine: questions[entree.key].domaine,
            correcte: questions[entree.key].estCorrecte(entree.value),
            le: le,
          ),
      ];

  /// Questions ratées, pour le récapitulatif de fin de quiz.
  List<Question> get questionsRatees => [
        for (var i = 0; i < questions.length; i++)
          if (estCorrecte(i) == false) questions[i],
      ];
}
