import 'dart:math';

import 'package:equitools_galop/domain/choix.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/progression.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/domain/session_quiz.dart';
import 'package:flutter_test/flutter_test.dart';

Question qcm(String id, {int choix = 7}) => Question(
      id: id,
      galopId: 'cavalier-1',
      domaine: Domaine.connaissanceCheval,
      type: TypeQuestion.qcm,
      enonce: 'Énoncé $id',
      choix: List.generate(choix, (i) => 'réponse $i'),
      bonneReponse: const [0],
      explication: 'Parce que.',
    );

void main() {
  group('Réponses proposées', () {
    test('4 réponses, dont toujours la bonne, sans doublon', () {
      final q = qcm('a');
      for (var graine = 0; graine < 50; graine++) {
        final affiches = choixAffiches(q, Random(graine));
        expect(affiches, hasLength(4));
        expect(affiches, contains(0));
        expect(affiches.toSet(), hasLength(4));
      }
    });

    test('les mauvaises réponses changent d’un tirage à l’autre', () {
      final q = qcm('a');
      final tirages = {for (var g = 0; g < 30; g++) (choixAffiches(q, Random(g))..sort()).join(',')};
      expect(tirages.length, greaterThan(5));
    });

    test('la bonne réponse change de place', () {
      final q = qcm('a');
      final places = {for (var g = 0; g < 30; g++) choixAffiches(q, Random(g)).indexOf(0)};
      expect(places.length, greaterThan(1));
    });

    test('moins de 4 choix : tous affichés', () {
      expect(choixAffiches(qcm('a', choix: 3), Random(1)), hasLength(3));
    });
  });

  group('Renouvellement des quiz', () {
    final pool = List.generate(45, (i) => qcm('q$i'));

    test('les questions jamais vues passent en premier', () {
      final vues = {for (var i = 0; i < 25; i++) 'q$i': DateTime(2026, 11, 1)};
      final session = SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool, vues: vues, random: Random(3));
      expect(session.questions.every((q) => !vues.containsKey(q.id)), isTrue);
    });

    test('ensuite, les plus anciennes', () {
      final vues = {
        for (var i = 0; i < 45; i++) 'q$i': DateTime(2026, 11, 1).add(Duration(hours: i)),
      };
      final session = SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool, vues: vues, random: Random(4));
      final ids = session.questions.map((q) => int.parse(q.id.substring(1))).toList()..sort();
      expect(ids, List.generate(20, (i) => i));
    });

    test('deux quiz de suite ne se ressemblent pas', () {
      final premier = SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool, random: Random(5));
      for (var i = 0; i < premier.questions.length; i++) {
        premier.repondre(i, [0]);
      }
      final vues = dernieresVues(premier.reponsesDonnees(DateTime(2026, 11, 30)));
      final second = SessionQuiz.tirer(galopId: 'cavalier-1', pool: pool, vues: vues, random: Random(6));
      final communes = second.questions.map((q) => q.id).toSet().intersection(premier.questions.map((q) => q.id).toSet());
      expect(communes, isEmpty);
    });

    test('dernière vue par question', () {
      final r = [
        ReponseDonnee(questionId: 'a', galopId: 'g', domaine: Domaine.soinsCheval, correcte: true, le: DateTime(2026, 1, 1)),
        ReponseDonnee(questionId: 'a', galopId: 'g', domaine: Domaine.soinsCheval, correcte: false, le: DateTime(2026, 3, 1)),
        ReponseDonnee(questionId: 'b', galopId: 'g', domaine: Domaine.soinsCheval, correcte: true, le: DateTime(2026, 2, 1)),
      ];
      expect(dernieresVues(r), {'a': DateTime(2026, 3, 1), 'b': DateTime(2026, 2, 1)});
    });
  });
}
