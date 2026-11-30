import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/progression.dart';
import 'package:equitools_galop/domain/repetition.dart';
import 'package:flutter_test/flutter_test.dart';

ReponseDonnee reponse(String id, bool correcte, DateTime le) => ReponseDonnee(
      questionId: id,
      galopId: 'cavalier-1',
      domaine: Domaine.soinsCheval,
      correcte: correcte,
      le: le,
    );

void main() {
  final lundi = DateTime(2026, 11, 30, 18, 45);

  test('Une question ratée revient le lendemain', () {
    final etats = mettreAJourRevisions({}, [reponse('q1', false, lundi)]);
    expect(etats['q1']!.palier, 0);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 12, 1));
    expect(questionsDues(etats, 'cavalier-1', lundi), isEmpty);
    expect(questionsDues(etats, 'cavalier-1', DateTime(2026, 12, 1, 7)), ['q1']);
  });

  test('Une question réussie jamais ratée n’entre pas en révision', () {
    expect(mettreAJourRevisions({}, [reponse('q1', true, lundi)]), isEmpty);
  });

  test('Paliers J+1, J+3, J+7, J+15 puis sortie', () {
    var etats = mettreAJourRevisions({}, [reponse('q1', false, DateTime(2026, 11, 1))]);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 11, 2));
    etats = mettreAJourRevisions(etats, [reponse('q1', true, DateTime(2026, 11, 2))]);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 11, 5));
    etats = mettreAJourRevisions(etats, [reponse('q1', true, DateTime(2026, 11, 5))]);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 11, 12));
    etats = mettreAJourRevisions(etats, [reponse('q1', true, DateTime(2026, 11, 12))]);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 11, 27));
    etats = mettreAJourRevisions(etats, [reponse('q1', true, DateTime(2026, 11, 27))]);
    expect(etats, isEmpty);
  });

  test('Une erreur renvoie au premier palier', () {
    var etats = mettreAJourRevisions({}, [reponse('q1', false, DateTime(2026, 11, 1))]);
    etats = mettreAJourRevisions(etats, [reponse('q1', true, DateTime(2026, 11, 2))]);
    etats = mettreAJourRevisions(etats, [reponse('q1', false, DateTime(2026, 11, 5))]);
    expect(etats['q1']!.palier, 0);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 11, 6));
  });

  test('Passage de mois et de l’heure d’hiver', () {
    final etats = mettreAJourRevisions({}, [reponse('q1', false, DateTime(2026, 10, 24, 23, 30))]);
    expect(etats['q1']!.prochaineDate, DateTime(2026, 10, 25));
    final fin = mettreAJourRevisions({}, [reponse('q2', false, DateTime(2026, 12, 31, 20))]);
    expect(fin['q2']!.prochaineDate, DateTime(2027, 1, 1));
  });

  test('Les questions les plus en retard passent d’abord, Galop par Galop', () {
    final etats = {
      'a': EtatRevision(questionId: 'a', galopId: 'cavalier-1', palier: 0, prochaineDate: DateTime(2026, 11, 28)),
      'b': EtatRevision(questionId: 'b', galopId: 'cavalier-1', palier: 1, prochaineDate: DateTime(2026, 11, 20)),
      'c': EtatRevision(questionId: 'c', galopId: 'cavalier-2', palier: 0, prochaineDate: DateTime(2026, 11, 1)),
      'd': EtatRevision(questionId: 'd', galopId: 'cavalier-1', palier: 0, prochaineDate: DateTime(2026, 12, 5)),
    };
    expect(questionsDues(etats, 'cavalier-1', lundi), ['b', 'a']);
  });
}
