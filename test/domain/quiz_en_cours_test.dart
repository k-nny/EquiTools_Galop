import 'dart:convert';

import 'package:equitools_galop/data/donnees_locales.dart';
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

  test('les quiz en cours sont sauvegardés avec les données locales', () {
    final session = SessionQuiz.tirer(galopId: 'cavalier-3', pool: pool, periode: 47)..repondre(0, [1]);
    final donnees = DonneesLocales(enCours: {'cavalier-3': QuizEnCours.depuisSession(session, DateTime(2026, 12, 1))});
    final relues = DonneesLocales.fromJson(jsonDecode(jsonEncode(donnees.toJson())) as Map<String, dynamic>);
    expect(relues.enCours['cavalier-3']!.repondues, 1);
    expect(relues.enCours['cavalier-3']!.total, 20);
  });

  test('un quiz en cours illisible est oublié, le reste est gardé', () {
    final relues = DonneesLocales.fromJson({
      'galop_vise': 3,
      'en_cours': [
        {'galop_id': 'cavalier-3'},
      ],
    });
    expect(relues.enCours, isEmpty);
    expect(relues.galopVise, 3);
  });
}
