import 'dart:math';

import 'package:equitools_galop/domain/choix.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/progression.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/domain/session_quiz.dart';
import 'package:flutter_test/flutter_test.dart';

Question qcm(String id, {Domaine domaine = Domaine.connaissanceCheval}) => Question(
      id: id,
      galopId: 'cavalier-1',
      domaine: domaine,
      type: TypeQuestion.qcm,
      enonce: 'Énoncé $id',
      choix: const ['a', 'b', 'c'],
      bonneReponse: const [1],
      explication: 'Parce que b.',
    );

void main() {
  test('Le tirage prend 20 questions au plus, sans doublon', () {
    final pool = List.generate(30, (i) => qcm('q$i'));
    final session = SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool, random: Random(1));
    expect(session.questions, hasLength(20));
    expect(session.questions.map((q) => q.id).toSet(), hasLength(20));
  });

  test('Avec moins de 20 questions, le quiz les prend toutes', () {
    final pool = List.generate(7, (i) => qcm('q$i'));
    final session = SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool);
    expect(session.questions, hasLength(7));
  });

  test('Note sur 20 et questions ratées', () {
    final session = SessionQuiz(galopId: 'cavalier-1', questions: [qcm('a'), qcm('b'), qcm('c'), qcm('d')]);
    session.repondre(0, [1]);
    session.repondre(1, [1]);
    session.repondre(2, [1]);
    session.repondre(3, [0]);
    expect(session.estTerminee, isTrue);
    expect(session.bonnes, 3);
    expect(session.noteSur20, 15);
    expect(session.questionsRatees.map((q) => q.id), ['d']);
    final resultat = session.resultat(DateTime(2026, 11, 30));
    expect(resultat.noteSur20, 15);
    expect(resultat.total, 4);
  });

  test('On ne change pas une réponse déjà donnée', () {
    final session = SessionQuiz(galopId: 'cavalier-1', questions: [qcm('a')]);
    session.repondre(0, [0]);
    expect(() => session.repondre(0, [1]), throwsStateError);
  });

  test('Un quiz non terminé ne produit pas de résultat', () {
    final session = SessionQuiz(galopId: 'cavalier-1', questions: [qcm('a'), qcm('b')]);
    session.repondre(0, [1]);
    expect(() => session.resultat(DateTime(2026, 11, 30)), throwsStateError);
  });

  test('Question d’ordre : correcte seulement dans le bon ordre', () {
    final question = Question.fromJson({
      'id': 'ordre',
      'domaine': 'soins_cheval',
      'type': 'ordre',
      'enonce': 'Remets dans l’ordre',
      'choix': ['Étrille', 'Bouchon', 'Brosse douce'],
      'explication': 'Ainsi.',
    }, galopId: 'cavalier-1');
    expect(question.bonneReponse, [0, 1, 2]);
    expect(question.estCorrecte([0, 1, 2]), isTrue);
    expect(question.estCorrecte([1, 0, 2]), isFalse);
  });

  test('Vrai/faux : choix Vrai et Faux par défaut', () {
    final question = Question.fromJson({
      'id': 'vf',
      'domaine': 'connaissances_generales',
      'type': 'vrai_faux',
      'enonce': 'Le casque reste attaché.',
      'bonne_reponse': [0],
      'explication': 'Vrai.',
    }, galopId: 'cavalier-1');
    expect(question.choix, ['Vrai', 'Faux']);
  });

  test('Une bonne réponse hors des choix est refusée', () {
    expect(
      () => Question.fromJson({
        'id': 'mauvaise',
        'domaine': 'connaissances_generales',
        'type': 'qcm',
        'enonce': 'Question',
        'choix': ['a', 'b'],
        'bonne_reponse': [5],
        'explication': 'x',
      }, galopId: 'cavalier-1'),
      throwsFormatException,
    );
  });

  test('Progression par domaine', () {
    final session = SessionQuiz(galopId: 'cavalier-1', questions: [
      qcm('a', domaine: Domaine.connaissanceCheval),
      qcm('b', domaine: Domaine.connaissanceCheval),
      qcm('c', domaine: Domaine.soinsCheval),
    ]);
    session.repondre(0, [1]);
    session.repondre(1, [0]);
    session.repondre(2, [1]);
    final taux = calculerProgression('cavalier-1', session.reponsesDonnees(DateTime(2026, 11, 30)));
    expect(taux, hasLength(5));
    final cheval = taux.firstWhere((t) => t.domaine == Domaine.connaissanceCheval);
    expect(cheval.bonnes, 1);
    expect(cheval.total, 2);
    expect(cheval.taux, 0.5);
    expect(taux.firstWhere((t) => t.domaine == Domaine.pratiqueAPied).taux, isNull);
    expect(calculerProgression('cavalier-2', session.reponsesDonnees(DateTime(2026, 11, 30))).every((t) => t.total == 0), isTrue);
  });

  group('Quiz découverte (sans compte)', () {
    Question large(String id) => Question(
          id: id,
          galopId: 'cavalier-1',
          domaine: Domaine.connaissanceCheval,
          type: TypeQuestion.qcm,
          enonce: 'Énoncé $id',
          choix: const ['bonne', 'm1', 'm2', 'm3', 'm4', 'm5'],
          bonneReponse: const [0],
          explication: 'Parce que.',
        );
    final pool = [
      for (var i = 0; i < 30; i++) large('g1-q$i'),
      for (var i = 0; i < 5; i++) large('auto-g1-carriere-$i'),
    ];

    test('toujours les mêmes 10 questions, jamais les questions générées', () {
      final a = SessionQuiz.decouverte(galopId: 'cavalier-1', pool: pool);
      final b = SessionQuiz.decouverte(galopId: 'cavalier-1', pool: pool.reversed.toList());
      expect(a.questions, hasLength(SessionQuiz.tailleDecouverte));
      expect(a.questions.map((q) => q.id), b.questions.map((q) => q.id));
      expect(a.questions.any((q) => q.id.startsWith('auto-')), isFalse);
      expect(a.compteDansLeQuota, isFalse);
    });

    test('toujours les mêmes réponses proposées', () {
      final a = SessionQuiz.decouverte(galopId: 'cavalier-1', pool: pool);
      final b = SessionQuiz.decouverte(galopId: 'cavalier-1', pool: pool);
      for (var i = 0; i < a.questions.length; i++) {
        final ca = choixAffiches(a.questions[i], Random(a.graineDesChoix(i)!));
        final cb = choixAffiches(b.questions[i], Random(b.graineDesChoix(i)!));
        expect(ca, cb);
      }
    });

    test('un quiz normal compte dans le quota, pas une révision', () {
      expect(SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool).compteDansLeQuota, isTrue);
      expect(SessionQuiz(galopId: 'cavalier-1', questions: const [], estRevision: true).compteDansLeQuota, isFalse);
      expect(SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool).graineDesChoix(0), isNull);
    });
  });
}
