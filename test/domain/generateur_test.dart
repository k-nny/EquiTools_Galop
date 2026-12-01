import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/galop.dart';
import 'package:equitools_galop/domain/generateur_carriere.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/domain/rotation.dart';
import 'package:flutter_test/flutter_test.dart';

Question exemple({List<String> variantes = const []}) => Question(
      id: 'g1-exemple',
      galopId: 'cavalier-1',
      domaine: Domaine.connaissanceCheval,
      type: TypeQuestion.qcm,
      enonce: 'Formulation 1',
      choix: const ['a', 'b', 'c', 'd'],
      bonneReponse: const [0],
      explication: 'x',
      variantes: variantes,
    );

void main() {
  group('Générateur de carrière', () {
    test('chaque Galop reçoit des questions de carrière et des figures à dessiner', () {
      for (final galop in Galop.cavalier) {
        final qs = GenerateurCarriere.pourPeriode(galop, 3);
        expect(qs.where((q) => q.type == TypeQuestion.dessin), isNotEmpty, reason: galop.libelle);
        expect(qs.where((q) => q.type == TypeQuestion.figure), isNotEmpty, reason: galop.libelle);
        for (final q in qs) {
          q.valider();
          expect(q.galopId, galop.id);
          expect(q.id, startsWith('auto-g${galop.niveau}-'));
        }
      }
    });

    test('toujours une carrière de 20 × 60, avec toutes les lettres', () {
      for (final galop in Galop.cavalier) {
        for (final q in GenerateurCarriere.pourPeriode(galop, 7)) {
          if (q.figure != null) expect(q.figure!.taille, TailleCarriere.c20x60);
        }
      }
      expect(TailleCarriere.c20x60.positions.keys.toSet(),
          containsAll(['K', 'V', 'E', 'S', 'H', 'F', 'P', 'B', 'R', 'M', 'D', 'L', 'X', 'I', 'G']));
    });

    test('même période → mêmes questions ; période suivante → d’autres', () {
      const galop = Galop(2);
      final ids = GenerateurCarriere.pourPeriode(galop, 10).map((q) => q.id).toList();
      expect(GenerateurCarriere.pourPeriode(galop, 10).map((q) => q.id).toList(), ids);
      final suivantes = {
        for (var p = 11; p < 15; p++) ...GenerateurCarriere.pourPeriode(galop, p).map((q) => q.id),
      };
      expect(suivantes.difference(ids.toSet()), isNotEmpty);
    });

    test('identifiants uniques dans une période', () {
      for (final galop in Galop.cavalier) {
        final ids = GenerateurCarriere.pourPeriode(galop, 1).map((q) => q.id).toList();
        expect(ids.toSet().length, ids.length);
      }
    });

    test('une lettre citée dans l’énoncé n’est jamais proposée comme réponse fausse', () {
      for (final galop in Galop.cavalier) {
        for (var periode = 0; periode < 12; periode++) {
          for (final q in GenerateurCarriere.pourPeriode(galop, periode).where((q) => q.type == TypeQuestion.figure)) {
            final citees = RegExp(r'\b[ABCDEFGHIKLMPRSVX]\b').allMatches(q.enonce).map((m) => m.group(0)).toSet();
            for (var i = 0; i < q.choix.length; i++) {
              if (q.bonneReponse.contains(i)) continue;
              expect(citees.contains(q.choix[i]), isFalse, reason: '${q.id} : ${q.choix[i]}');
            }
          }
        }
      }
    });

    test('les lettres face à face', () {
      expect(GenerateurCarriere.face('K'), 'F');
      expect(GenerateurCarriere.face('S'), 'R');
      expect(GenerateurCarriere.face('P'), 'V');
      expect(GenerateurCarriere.face('A'), 'C');
    });
  });

  group('Rotation', () {
    test('une période dure 7 jours', () {
      final lundi = DateTime.utc(2026, 11, 30, 10);
      final p = numeroPeriode(lundi);
      expect(numeroPeriode(lundi.add(const Duration(days: 6))), p);
      expect(numeroPeriode(lundi.add(const Duration(days: 7))), p + 1);
      expect(debutPeriode(p + 1).isAfter(lundi), isTrue);
    });

    test('l’empreinte est stable', () {
      expect(empreinte('g1-allures-pas'), empreinte('g1-allures-pas'));
      expect(empreinte('a'), isNot(empreinte('b')));
    });

    test('la formulation change d’une période à l’autre', () {
      final q = exemple(variantes: ['Formulation 2', 'Formulation 3']);
      final vues = {for (var p = 0; p < 3; p++) formulationDePeriode(q, p).enonce};
      expect(vues, {'Formulation 1', 'Formulation 2', 'Formulation 3'});
      expect(formulationDePeriode(q, 5).enonce, formulationDePeriode(q, 5).enonce);
      expect(formulationDePeriode(q, 5).enonce, isNot(formulationDePeriode(q, 6).enonce));
    });

    test('sans variante, la question reste la même', () {
      final q = exemple();
      expect(formulationDePeriode(q, 42).enonce, 'Formulation 1');
    });

    test('la réponse ne change pas avec la formulation', () {
      final q = exemple(variantes: ['Autre']);
      final v = formulationDePeriode(q, 1);
      expect(v.choix, q.choix);
      expect(v.bonneReponse, q.bonneReponse);
      expect(v.id, q.id);
    });
  });
}
