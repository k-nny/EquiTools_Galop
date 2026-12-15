import 'dart:math';

import 'package:equitools_galop/data/depot_local.dart';
import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/domain/cartes.dart';
import 'package:equitools_galop/domain/defi_chrono.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/domain/session_quiz.dart';
import 'package:equitools_galop/features/cartes/cartes_ecran.dart';
import 'package:equitools_galop/features/defi/defi_chrono_ecran.dart';
import 'package:equitools_galop/features/quiz/quiz_ecran.dart';
import 'package:equitools_galop/features/reglages/sauvegarde_ecran.dart';
import 'package:equitools_galop/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Question vf(String id, {required bool vrai}) => Question(
      id: id,
      galopId: 'cavalier-1',
      domaine: Domaine.connaissanceCheval,
      type: TypeQuestion.vraiFaux,
      enonce: 'Affirmation $id',
      choix: const ['Vrai', 'Faux'],
      bonneReponse: [vrai ? 0 : 1],
      explication: 'Explication de $id.',
    );

Widget appli(Widget ecran, DepotLocal depot) => ProviderScope(
      overrides: [
        depotLocalProvider.overrideWithValue(depot),
        horlogeProvider.overrideWithValue(() => DateTime(2026, 12, 15, 10)),
      ],
      child: MaterialApp(home: ecran),
    );

void main() {
  testWidgets('Quiz découverte : réponse, correction, résultat', (tester) async {
    final depot = DepotLocal(StockageMemoire());
    final session = SessionQuiz(
      galopId: 'cavalier-1',
      questions: [vf('a', vrai: true), vf('b', vrai: false)],
      estDecouverte: true,
    );
    await tester.pumpWidget(appli(QuizEcran(session: session, random: Random(1)), depot));
    await tester.pump();

    expect(find.text('Affirmation a'), findsOneWidget);
    await tester.tap(find.text('Vrai'));
    await tester.pumpAndSettle();
    expect(find.text('Bonne réponse'), findsOneWidget);
    await tester.tap(find.text('Question suivante'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vrai'));
    await tester.pumpAndSettle();
    expect(find.text('Pas tout à fait'), findsOneWidget);
    expect(find.textContaining('La bonne réponse : Faux'), findsOneWidget);
    await tester.tap(find.text('Voir mon résultat'));
    await tester.pumpAndSettle();

    expect(find.text('10 / 20'), findsOneWidget);
    expect(find.text('1 bonnes réponses sur 2'), findsOneWidget);
    // Un quiz découverte n'entre pas dans la progression.
    expect(depot.donnees.quiz, isEmpty);
  });

  testWidgets('Défi chrono : règles et record affichés', (tester) async {
    final depot = DepotLocal(StockageMemoire())
      ..modifier((d) => d.copyWith(recordsChrono: {
            'cavalier-1': RecordChrono(points: 87, bonnes: 8, le: DateTime(2026, 12, 1)),
          }));
    await tester.pumpWidget(appli(
      DefiChronoEcran(galopId: 'cavalier-1', questions: [for (var i = 0; i < 10; i++) vf('q$i', vrai: i.isEven)]),
      depot,
    ));
    await tester.pump();
    expect(find.text('10 questions, 100 secondes'), findsOneWidget);
    expect(find.textContaining('Ton record : 87 points'), findsOneWidget);
    expect(find.text('Commencer'), findsOneWidget);
  });

  testWidgets('Cartes : retourner une carte, la noter « Je savais »', (tester) async {
    final depot = DepotLocal(StockageMemoire());
    const carte = Carte(id: 'lex:Garrot', recto: 'Garrot', verso: 'Saillie à la base de l’encolure.', galop: 1);
    await tester.pumpWidget(appli(const SeanceCartesEcran(paquet: Paquet.lexique, cartes: [carte]), depot));
    await tester.pump();

    expect(find.text('Garrot'), findsOneWidget);
    await tester.tap(find.text('Retourner la carte'));
    await tester.pumpAndSettle();
    expect(find.text('Saillie à la base de l’encolure.'), findsOneWidget);
    await tester.tap(find.text('Je savais'));
    await tester.pumpAndSettle();

    expect(find.text('Séance terminée'), findsOneWidget);
    expect(depot.donnees.cartes['lex:Garrot']!.boite, 1);
    expect(depot.donnees.cartes['lex:Garrot']!.prochainJour, '2026-12-16');
  });

  testWidgets('Sauvegarde : un texte qui n’en est pas une est refusé', (tester) async {
    final depot = DepotLocal(StockageMemoire());
    await tester.pumpWidget(appli(const SauvegardeEcran(), depot));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'bonjour');
    await tester.pump();
    await tester.tap(find.text('Importer cette sauvegarde'));
    await tester.pumpAndSettle();
    expect(find.text('Ce texte n’est pas une sauvegarde EquiTools Galop.'), findsOneWidget);
  });

  test('Sauvegarde : export puis import redonnent la même progression', () {
    final depot = DepotLocal(StockageMemoire())
      ..modifier((d) => d.copyWith(fichesLues: {'g1-fiche-corps'}, galopVise: 3, accueilVu: true));
    final texte = depot.exporter(DateTime(2026, 12, 15));
    final relu = DepotLocal.lireExport(texte);
    expect(relu.fichesLues, {'g1-fiche-corps'});
    expect(relu.galopVise, 3);
    expect(relu.accueilVu, isTrue);
    expect(() => DepotLocal.lireExport('{"a":1}'), throwsFormatException);
  });

  test('Points du défi chrono', () {
    expect(DefiChrono.points(bonnes: 8, secondesRestantes: 23, fini: true), 84);
    expect(DefiChrono.points(bonnes: 8, secondesRestantes: 23, fini: false), 80);
  });

  test('DonneesLocales : nouvelles données v12, aller-retour', () {
    final d = DonneesLocales(
      cartes: const {'lex:Garrot': EtatCarte(boite: 2, prochainJour: '2026-12-18', erreurs: 1)},
      badgesVus: const {'serie-7'},
      accueilVu: true,
      rappelActif: true,
      rappelHeure: 19,
    );
    final relu = DonneesLocales.fromJson(d.toJson());
    expect(relu.cartes['lex:Garrot']!.boite, 2);
    expect(relu.cartes['lex:Garrot']!.erreurs, 1);
    expect(relu.badgesVus, {'serie-7'});
    expect(relu.rappelActif, isTrue);
    expect(relu.rappelHeure, 19);
    // Données d'avant la v12 : l'élève connaît déjà l'app.
    expect(DonneesLocales.fromJson({'quiz': <Object>[]}).accueilVu, isTrue);
    expect(DonneesLocales.fromJson({'quiz': <Object>[], 'accueil_vu': false}).accueilVu, isFalse);
  });
}
