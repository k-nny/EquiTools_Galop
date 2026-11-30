import 'dart:convert';

import 'package:equitools_galop/data/depot_local.dart';
import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/offre.dart';
import 'package:equitools_galop/domain/progression.dart';
import 'package:equitools_galop/domain/quota.dart';
import 'package:equitools_galop/domain/repetition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Premier lancement : données vides', () {
    final depot = DepotLocal(StockageMemoire());
    expect(depot.donnees.trancheAge, isNull);
    expect(depot.donnees.galopVise, 1);
    expect(depot.donnees.offreSimulee, NiveauOffre.gratuit);
  });

  test('Les données survivent à un redémarrage', () {
    final stockage = StockageMemoire();
    final le = DateTime(2026, 11, 30, 15, 12);
    DepotLocal(stockage).modifier((d) => d.copyWith(
          galopVise: 3,
          offreSimulee: NiveauOffre.medium,
          trancheAge: TrancheAge.moinsDe15,
          quiz: [QuizTermine(galopId: 'cavalier-3', termineLe: le, bonnes: 15, total: 20)],
          reponses: [
            ReponseDonnee(
              questionId: 'g3-q',
              galopId: 'cavalier-3',
              domaine: Domaine.soinsCheval,
              correcte: false,
              le: le,
            ),
          ],
          revisions: {
            'g3-q': EtatRevision(
              questionId: 'g3-q',
              galopId: 'cavalier-3',
              palier: 2,
              prochaineDate: DateTime(2026, 12, 7),
            ),
          },
        ));

    final relu = DepotLocal(stockage).donnees;
    expect(relu.galopVise, 3);
    expect(relu.offreSimulee, NiveauOffre.medium);
    expect(relu.trancheAge, TrancheAge.moinsDe15);
    expect(relu.quiz.single.termineLe, le);
    expect(relu.quiz.single.noteSur20, 15);
    expect(relu.reponses.single.domaine, Domaine.soinsCheval);
    expect(relu.reponses.single.correcte, isFalse);
    expect(relu.revisions['g3-q']!.palier, 2);
    expect(relu.revisions['g3-q']!.prochaineDate, DateTime(2026, 12, 7));
  });

  test('Des données abîmées ne bloquent pas le démarrage', () {
    final stockage = StockageMemoire({DepotLocal.cle: '{pas du json'});
    expect(DepotLocal(stockage).donnees.trancheAge, isNull);
    final mauvaisType = StockageMemoire({DepotLocal.cle: jsonEncode({'quiz': 'oups'})});
    expect(DepotLocal(mauvaisType).donnees.quiz, isEmpty);
  });

  test('Seules les 5000 dernières réponses sont gardées', () {
    final le = DateTime(2026, 11, 30);
    final reponses = List.generate(
      5003,
      (i) => ReponseDonnee(
        questionId: 'q$i',
        galopId: 'cavalier-1',
        domaine: Domaine.connaissanceCheval,
        correcte: true,
        le: le,
      ),
    );
    final d = const DonneesLocales().copyWith(reponses: reponses);
    expect(d.reponses, hasLength(DonneesLocales.reponsesMax));
    expect(d.reponses.first.questionId, 'q3');
  });
}
