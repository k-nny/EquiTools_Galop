import 'dart:convert';

import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/domain/quiz_en_cours.dart';
import 'package:equitools_galop/domain/session_quiz.dart';
import 'package:flutter_test/flutter_test.dart';

Question qcm(String id) => Question(
      id: id,
      galopId: 'cavalier-3',
      domaine: Domaine.connaissanceCheval,
      type: TypeQuestion.qcm,
      enonce: 'Énoncé $id',
      choix: const ['a', 'b', 'c', 'd'],
      bonneReponse: const [1],
      explication: 'Parce que b.',
    );

void main() {
  final pool = [for (var i = 0; i < 30; i++) qcm('q$i')];

  test('un quiz commencé se reprend à la question suivante, avec ses réponses', () {
    final session = SessionQuiz.tirer(galopId: 'cavalier-3', pool: pool, periode: 47);
    session.repondre(0, [1]);
    session.repondre(1, [2]);
    expect(session.seReprend, isTrue);

    final garde = QuizEnCours.depuisSession(session, DateTime(2026, 12, 1, 14));
    final relu = QuizEnCours.fromJson(jsonDecode(jsonEncode(garde.toJson())) as Map<String, dynamic>);
    final reprise = relu.restaurer(pool.reversed.toList())!;

    expect(reprise.questions.map((q) => q.id), session.questions.map((q) => q.id));
    expect(reprise.prochaineQuestion, 2);
    expect(reprise.nombreRepondues, 2);
    expect(reprise.estCorrecte(0), isTrue);
    expect(reprise.estCorrecte(1), isFalse);
    expect(reprise.periode, 47);
  });

  test('si une question a disparu du contenu, le quiz ne se reprend pas', () {
    final session = SessionQuiz.tirer(galopId: 'cavalier-3', pool: pool, periode: 47)..repondre(0, [1]);
    final garde = QuizEnCours.depuisSession(session, DateTime(2026, 12, 1));
    final sansLaPremiere = pool.where((q) => q.id != session.questions.first.id).toList();
    expect(garde.restaurer(sansLaPremiere), isNull);
  });

  test('ni la découverte ni la révision ne se reprennent', () {
    expect(SessionQuiz.decouverte(galopId: 'cavalier-3', pool: pool).seReprend, isFalse);
    expect(SessionQuiz(galopId: 'cavalier-3', questions: pool.take(3).toList(), estRevision: true, periode: 1).seReprend,
        isFalse);
  });

  test('lit le document créé par le serveur (/api/quiz-commence)', () {
    final quiz = QuizEnCours.fromJson({
      'galopId': 'cavalier-3',
      'periode': 47,
      'questions': ['q1', 'q2', 'q3'],
      'reponses': <String, dynamic>{},
      'misAJourLe': '2026-12-01T10:00:00.000Z',
    });
    expect(quiz.repondues, 0);
    expect(quiz.total, 3);
    expect(quiz.restaurer(pool)!.prochaineQuestion, 0);
  });

  test('l’app n’écrit que les réponses et la date (règles Firestore)', () {
    final session = SessionQuiz.tirer(galopId: 'cavalier-3', pool: pool, periode: 47)..repondre(0, [2]);
    final champs = QuizEnCours.depuisSession(session, DateTime.utc(2026, 12, 1, 14)).champsReponses();
    expect(champs.keys, unorderedEquals(['reponses', 'misAJourLe']));
    expect(champs['reponses'], {
      '0': [2],
    });
    expect(champs['misAJourLe'], '2026-12-01T14:00:00.000Z');
  });

  test('un document illisible est ignoré', () {
    expect(QuizEnCours.lire({'galopId': 'cavalier-3'}), isNull);
  });
}
