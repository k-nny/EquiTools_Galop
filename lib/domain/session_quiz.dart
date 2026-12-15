import 'dart:math';

import 'progression.dart';
import 'question.dart';
import 'quota.dart';
import 'rotation.dart';

/// Un quiz en cours : questions tirées, réponses données une seule fois.
class SessionQuiz {
  SessionQuiz({
    required this.galopId,
    required List<Question> questions,
    this.estRevision = false,
    this.estDecouverte = false,
    this.estExamen = false,
    this.periode,
    Map<int, List<int>> reponses = const {},
  }) : questions = List.unmodifiable(questions) {
    reponses.forEach((index, reponse) => repondre(index, reponse));
  }

  /// Période de rotation d'où viennent les questions (formulations et
  /// questions générées) : sert à retrouver les mêmes questions pour
  /// reprendre le quiz plus tard. `null` : quiz qui ne se reprend pas.
  final int? periode;

  /// Le quiz peut-il être repris plus tard, là où on l'a laissé ?
  bool get seReprend => periode != null && compteDansLeQuota;

  /// Réponses déjà données, par indice de question.
  Map<int, List<int>> get reponses => Map.unmodifiable(_reponses);

  /// Première question sans réponse (où reprendre), ou la dernière si tout
  /// est répondu.
  int get prochaineQuestion {
    for (var i = 0; i < questions.length; i++) {
      if (!_reponses.containsKey(i)) return i;
    }
    return questions.isEmpty ? 0 : questions.length - 1;
  }

  /// Session de révision espacée : elle ne compte pas comme un quiz et ne
  /// consomme donc pas de quota.
  final bool estRevision;

  /// Quiz découverte, sans compte : toujours les mêmes questions, avec les
  /// mêmes réponses proposées. Il ne compte pas dans un quota.
  final bool estDecouverte;

  /// Examen blanc : plus long, tous les domaines, corrigé seulement à la fin.
  /// Il compte comme un quiz du mois.
  final bool estExamen;

  /// La correction s'affiche-t-elle après chaque réponse ?
  bool get corrigeAuFurEtAMesure => !estExamen;

  /// Le quiz est-il décompté du quota du mois (à la première réponse) ?
  bool get compteDansLeQuota => !estRevision && !estDecouverte;

  /// Taille du quiz découverte.
  static const tailleDecouverte = 10;

  /// Quiz découverte : [tailleDecouverte] questions fixes du Galop, prises
  /// parmi les questions écrites (pas les questions générées chaque semaine),
  /// toujours dans le même ordre. Les réponses affichées sont fixes elles
  /// aussi (voir [graineDesChoix]).
  factory SessionQuiz.decouverte({required String galopId, required List<Question> pool}) {
    final ecrites = [for (final q in pool) if (!q.id.startsWith('auto-')) q]..sort((a, b) => a.id.compareTo(b.id));
    ecrites.shuffle(Random(empreinte('decouverte/$galopId')));
    return SessionQuiz(
      galopId: galopId,
      questions: ecrites.take(tailleDecouverte).toList(),
      estDecouverte: true,
    );
  }

  /// Graine du tirage des réponses affichées : fixe pour le quiz découverte
  /// (mêmes réponses à chaque fois), `null` sinon (tirage au hasard).
  int? graineDesChoix(int index) => estDecouverte ? empreinte('decouverte/${questions[index].id}') : null;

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
    int? periode,
  }) {
    final hasard = random ?? Random();
    final jamaisVues = [for (final q in pool) if (!vues.containsKey(q.id)) q]..shuffle(hasard);
    final dejaVues = [for (final q in pool) if (vues.containsKey(q.id)) q]
      ..shuffle(hasard)
      ..sort((a, b) => vues[a.id]!.compareTo(vues[b.id]!));
    final choisies = [...jamaisVues, ...dejaVues].take(taille).toList()..shuffle(hasard);
    return SessionQuiz(galopId: galopId, questions: choisies, periode: periode);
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
      examen: estExamen,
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
