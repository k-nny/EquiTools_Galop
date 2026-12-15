import 'dart:convert';
import 'dart:math';

import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/examen.dart';
import 'package:equitools_galop/domain/fiche.dart';
import 'package:equitools_galop/domain/lexique.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/domain/quiz_en_cours.dart';
import 'package:equitools_galop/domain/recherche.dart';
import 'package:equitools_galop/domain/serie.dart';
import 'package:equitools_galop/domain/session_quiz.dart';
import 'package:flutter_test/flutter_test.dart';

Question qcm(String id, Domaine domaine, {int difficulte = 1}) => Question(
      id: id,
      galopId: 'cavalier-2',
      domaine: domaine,
      type: TypeQuestion.qcm,
      enonce: 'Énoncé $id',
      choix: const ['a', 'b', 'c', 'd'],
      bonneReponse: const [0],
      explication: 'Parce que a.',
      difficulte: difficulte,
    );

void main() {
  group('Série de jours', () {
    final lundi = DateTime(2026, 12, 14, 18);
    test('jours consécutifs jusqu’à aujourd’hui', () {
      final jours = {'2026-12-12', '2026-12-13', '2026-12-14'};
      expect(serieActuelle(jours, lundi), 3);
    });
    test('la série d’hier tient encore aujourd’hui, pas après-demain', () {
      final jours = {'2026-12-12', '2026-12-13'};
      expect(serieActuelle(jours, lundi), 2);
      expect(serieActuelle(jours, DateTime(2026, 12, 15)), 0);
    });
    test('jours de la semaine et passage du mois', () {
      final jours = {'2026-11-30', '2026-12-01', '2026-12-14', '2026-12-08'};
      expect(joursCetteSemaine(jours, lundi), 2);
      expect(serieActuelle({'2026-11-30', '2026-12-01'}, DateTime(2026, 12, 1)), 2);
    });
    test('jours avant l’examen', () {
      expect(joursAvant(DateTime(2026, 12, 24), lundi), 10);
      expect(joursAvant(DateTime(2026, 12, 14), lundi), 0);
      expect(joursAvant(DateTime(2026, 12, 10), lundi), -4);
    });
    test('on ne garde que 400 jours', () {
      var jours = <String>{};
      for (var i = 0; i < 450; i++) {
        jours = avecJour(jours, DateTime(2025, 1, 1 + i));
      }
      expect(jours.length, 400);
      expect(jours, contains(cleJour(DateTime(2025, 1, 450))));
    });
  });

  group('Recherche', () {
    const fiches = [
      Fiche(id: 'g3-a', galopId: 'cavalier-3', domaine: Domaine.connaissanceCheval, titre: 'Le pied du cheval', rang: 1,
          contenu: 'La **fourchette** amortit le choc. La sole est plus tendre.'),
      Fiche(id: 'g3-b', galopId: 'cavalier-3', domaine: Domaine.soinsCheval, titre: 'Le pansage', rang: 2,
          contenu: 'On cure les pieds et la fourchette avec le cure-pied.'),
    ];
    test('sans accents ni majuscules', () {
      expect(normaliser('Épaule  À-côté'), 'epaule a cote');
    });
    test('titre avant texte, mots tous présents', () {
      final r = rechercherFiches('fourchette pied', fiches);
      expect(r.map((e) => e.fiche.id), ['g3-a', 'g3-b']);
      expect(rechercherFiches('fourchette tendre', fiches).single.fiche.id, 'g3-a');
      expect(rechercherFiches('x', fiches), isEmpty);
    });
    test('lexique', () {
      const mots = [
        MotLexique(mot: 'Garrot', definition: 'Saillie à la base de l’encolure.', galop: 1),
        MotLexique(mot: 'Grasset', definition: 'Articulation du postérieur.', galop: 3),
      ];
      expect(rechercherLexique('garrot', mots).single.mot, 'Garrot');
    });
  });

  group('Examen blanc', () {
    final pool = [
      for (var i = 0; i < 40; i++) qcm('cc$i', Domaine.connaissanceCheval, difficulte: 1 + i % 3),
      for (var i = 0; i < 20; i++) qcm('sc$i', Domaine.soinsCheval),
      for (var i = 0; i < 4; i++) qcm('cg$i', Domaine.connaissancesGenerales),
    ];
    test('30 questions, tous les domaines, au moins 3 chacun', () {
      final tirees = ExamenBlanc.tirer(pool, random: Random(1));
      expect(tirees.length, ExamenBlanc.taille);
      expect(tirees.map((q) => q.id).toSet().length, ExamenBlanc.taille);
      for (final d in [Domaine.connaissanceCheval, Domaine.soinsCheval, Domaine.connaissancesGenerales]) {
        expect(tirees.where((q) => q.domaine == d).length, greaterThanOrEqualTo(3));
      }
    });
    test('les plus difficiles d’abord dans chaque domaine', () {
      final cc = ExamenBlanc.tirer(pool, random: Random(2)).where((q) => q.domaine == Domaine.connaissanceCheval);
      expect(cc.every((q) => q.difficulte >= 2), isTrue);
    });
    test('un examen corrigé à la fin, repris en mode examen', () {
      final questions = ExamenBlanc.tirer(pool, random: Random(3));
      final session = SessionQuiz(galopId: 'cavalier-2', questions: questions, periode: 10, estExamen: true);
      session.repondre(0, [0]);
      expect(session.corrigeAuFurEtAMesure, isFalse);
      final garde = QuizEnCours.depuisSession(session, DateTime(2026, 12, 14));
      final relu = QuizEnCours.fromJson(jsonDecode(jsonEncode(garde.toJson())) as Map<String, dynamic>);
      expect(relu.estExamen, isTrue);
      expect(relu.restaurer(pool)!.estExamen, isTrue);
      final taux = ExamenBlanc.parDomaine(session.questions, {0: [0]});
      expect(taux.fold<int>(0, (n, t) => n + t.total), ExamenBlanc.taille);
      expect(taux.fold<int>(0, (n, t) => n + t.bonnes), 1);
    });
  });

  group('Questions de zone', () {
    final q = Question(
      id: 'g1-sch-zone-garrot',
      galopId: 'cavalier-1',
      domaine: Domaine.connaissanceCheval,
      type: TypeQuestion.zone,
      enonce: 'Touche le garrot.',
      choix: const ['Garrot', 'Croupe'],
      bonneReponse: const [0],
      explication: '…',
      illustration: const Illustration(schema: 'cheval'),
      zones: const [ZoneSchema(0.4, 0.34, 0.05), ZoneSchema(0.67, 0.35, 0.05)],
    );
    test('la zone la plus proche du doigt l’emporte', () {
      expect(q.zoneTouchee(0.41, 0.35), 0);
      expect(q.zoneTouchee(0.66, 0.36), 1);
    });
    test('hors de toute zone : aucune', () {
      expect(q.zoneTouchee(0.1, 0.9), 2);
      expect(q.estCorrecte([q.zoneTouchee(0.1, 0.9)]), isFalse);
      expect(q.estCorrecte([q.zoneTouchee(0.4, 0.34)]), isTrue);
    });
    test('lu depuis le JSON du contenu', () {
      final lue = Question.fromJson({
        'id': 'g1-sch-zone-x', 'domaine': 'connaissance_cheval', 'type': 'zone', 'enonce': 'Touche…',
        'choix': ['A', 'B'], 'bonne_reponse': [1], 'explication': '…', 'difficulte': 1,
        'illustration': {'schema': 'cheval'}, 'zones': [[0.1, 0.1, 0.05], [0.9, 0.9, 0.05]], 'fiche': 'g1-fiche-corps',
      }, galopId: 'cavalier-1');
      expect(lue.estZone, isTrue);
      expect(lue.ficheId, 'g1-fiche-corps');
      expect(lue.zoneTouchee(0.88, 0.9), 1);
    });
  });

  test('Données locales v11 : aller-retour JSON', () {
    final d = DonneesLocales(
      fichesLues: const {'g1-fiche-corps'},
      favoris: const {'g2-fiche-robes'},
      joursActifs: const {'2026-12-14'},
      dateExamen: DateTime(2027, 3, 20),
      theme: ThemeChoisi.sombre,
      tailleTexte: 1.2,
    );
    final relu = DonneesLocales.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
    expect(relu.fichesLues, {'g1-fiche-corps'});
    expect(relu.favoris, {'g2-fiche-robes'});
    expect(relu.joursActifs, {'2026-12-14'});
    expect(relu.dateExamen, DateTime(2027, 3, 20));
    expect(relu.theme, ThemeChoisi.sombre);
    expect(relu.tailleTexte, 1.2);
    // Anciennes données (v10) : valeurs par défaut.
    final ancien = DonneesLocales.fromJson({'galop_vise': 2});
    expect(ancien.theme, ThemeChoisi.systeme);
    expect(ancien.fichesLues, isEmpty);
  });
}
