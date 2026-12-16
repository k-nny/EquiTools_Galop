import 'dart:convert';
import 'dart:io';

import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:flutter_test/flutter_test.dart';

/// Questions « Touche … » sur le cheval : chaque partie est délimitée par
/// un polygone (assets/schemas/schemas.json, régions du schéma « cheval »).
void main() {
  // Un carré (0,2 → 0,6) et, dedans, un petit carré (0,3 → 0,4).
  const grand = ZoneSchema.partie(x: 0.5, y: 0.5, polygones: [
    [(x: 0.2, y: 0.2), (x: 0.6, y: 0.2), (x: 0.6, y: 0.6), (x: 0.2, y: 0.6)],
  ]);
  const petit = ZoneSchema.partie(x: 0.35, y: 0.35, polygones: [
    [(x: 0.3, y: 0.3), (x: 0.4, y: 0.3), (x: 0.4, y: 0.4), (x: 0.3, y: 0.4)],
  ]);
  // Deux morceaux (membre proche et membre éloigné).
  const deuxMorceaux = ZoneSchema.partie(x: 0.75, y: 0.85, polygones: [
    [(x: 0.7, y: 0.8), (x: 0.8, y: 0.8), (x: 0.8, y: 0.9), (x: 0.7, y: 0.9)],
    [(x: 0.85, y: 0.8), (x: 0.95, y: 0.8), (x: 0.95, y: 0.9), (x: 0.85, y: 0.9)],
  ]);
  const q = Question(
    id: 'g3-sch-zone-test',
    galopId: 'cavalier-3',
    domaine: Domaine.connaissanceCheval,
    type: TypeQuestion.zone,
    enonce: 'Touche…',
    choix: ['Grand', 'Petit', 'Membre'],
    bonneReponse: [0],
    explication: '…',
    illustration: Illustration(schema: 'cheval'),
    zones: [grand, petit, deuxMorceaux],
  );

  group('Parties délimitées', () {
    test('le doigt dans la partie la sélectionne, même loin de son centre', () {
      expect(q.zoneTouchee(0.22, 0.58), 0);
      expect(q.zoneTouchee(0.59, 0.21), 0);
    });
    test('deux parties superposées : la plus petite l’emporte', () {
      expect(q.zoneTouchee(0.35, 0.35), 1);
      expect(q.zoneTouchee(0.45, 0.45), 0);
    });
    test('une partie en deux morceaux', () {
      expect(q.zoneTouchee(0.75, 0.85), 2);
      expect(q.zoneTouchee(0.9, 0.85), 2);
      expect(q.zoneTouchee(0.825, 0.85), 3, reason: 'entre les deux morceaux, à plus de la marge');
    });
    test('juste au bord (dans la marge) : compte ; plus loin : aucune partie', () {
      expect(q.zoneTouchee(0.61, 0.4), 0);
      expect(q.zoneTouchee(0.65, 0.4), 3);
    });
    test('lu depuis le JSON du contenu', () {
      final z = ZoneSchema.fromJson({
        'centre': [0.5, 0.5],
        'polygones': [
          [[0.2, 0.2], [0.6, 0.2], [0.6, 0.6], [0.2, 0.6]],
        ],
      });
      expect(z.estPartie, isTrue);
      expect(z.contient(0.3, 0.5), isTrue);
      expect(z.contient(0.7, 0.5), isFalse);
      // L'ancien format (rond) reste lu.
      final rond = ZoneSchema.fromJson([0.1, 0.2, 0.05]);
      expect(rond.estPartie, isFalse);
      expect(rond.rayon, 0.05);
    });
  });

  group('Épaule du cheval (contenu réel)', () {
    late Question epaule;
    setUpAll(() {
      final json = jsonDecode(File('assets/contenu/galop1.json').readAsStringSync()) as Map<String, dynamic>;
      final brute = (json['questions'] as List).cast<Map<String, dynamic>>().firstWhere((q) => q['id'] == 'g1-sch-zone-epaule');
      epaule = Question.fromJson(brute, galopId: 'cavalier-1');
    });
    const rapport = 760 / 1000;
    int touche(double x, double y) => epaule.zoneTouchee(x / 1000, y / 760, rapport: rapport);
    const bonne = 'Épaule';

    test('les zones sont des parties délimitées', () {
      expect(epaule.zones.every((z) => z.estPartie), isTrue);
    });
    test('toute l’épaule compte : du garrot jusqu’à la pointe de l’épaule', () {
      for (final p in [(330, 340), (341, 401), (370, 300), (300, 380), (360, 410)]) {
        expect(epaule.choix[touche(p.$1.toDouble(), p.$2.toDouble())], bonne, reason: '$p');
      }
    });
    test('l’encolure, le poitrail et le garrot ne sont pas l’épaule', () {
      expect(epaule.choix[touche(280, 260)], 'Encolure');
      expect(epaule.choix[touche(292, 430)], 'Poitrail');
      expect(epaule.choix[touche(396, 258)], 'Garrot');
    });
  });
}
