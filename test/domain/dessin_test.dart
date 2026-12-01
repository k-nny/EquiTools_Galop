import 'dart:math';
import 'dart:ui' show Offset;

import 'package:equitools_galop/domain/figures/comparaison.dart';
import 'package:equitools_galop/domain/figures/figure_reprise.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:flutter_test/flutter_test.dart';

const t = TailleCarriere.c20x60;

/// Simule un tracé à main levée : décalage constant et petit tremblement.
List<Offset> aMainLevee(List<Offset> cible, {Offset decalage = Offset.zero, double tremblement = 0.6, int graine = 1}) {
  final r = Random(graine);
  return [
    for (final p in cible)
      p + decalage + Offset((r.nextDouble() - 0.5) * 2 * tremblement, (r.nextDouble() - 0.5) * 2 * tremblement),
  ];
}

void main() {
  group('Figures', () {
    test('la diagonale H-X-F part de H et arrive en F', () {
      final pts = const LigneLettres(['H', 'X', 'F'], '').points(t);
      expect(pts.first, const Offset(0, 6));
      expect(pts.last, const Offset(20, 54));
    });

    test('un cercle de 20 m en A part de A, reste dans la carrière et revient en A', () {
      final pts = const Cercle(lettre: 'A', diametre: 20, main: Main.gauche).points(t);
      expect((pts.first - const Offset(10, 60)).distance, lessThan(0.01));
      expect((pts.last - pts.first).distance, lessThan(0.01));
      for (final p in pts) {
        expect(p.dx, inInclusiveRange(-0.01, 20.01));
        expect(p.dy, inInclusiveRange(39.99, 60.01));
      }
    });

    test('à main gauche, un cercle en A part vers la droite (vers F)', () {
      final pts = const Cercle(lettre: 'A', diametre: 20, main: Main.gauche).points(t);
      expect(pts[5].dx, greaterThan(10));
      final droite = const Cercle(lettre: 'A', diametre: 20, main: Main.droite).points(t);
      expect(droite[5].dx, lessThan(10));
    });

    test('une volte de 10 m en E reste dans la moitié gauche', () {
      final pts = const Cercle(lettre: 'E', diametre: 10, main: Main.gauche).points(t);
      for (final p in pts) {
        expect(p.dx, inInclusiveRange(-0.01, 10.01));
      }
    });

    test('la demi-volte revient sur la piste, du même grand côté', () {
      for (final renversee in [false, true]) {
        final pts = DemiVolte(lettre: 'B', diametre: 10, main: Main.gauche, renversee: renversee).points(t);
        expect(pts.first.dx, closeTo(20, 0.01));
        expect(pts.last.dx, closeTo(20, 0.01));
        expect(pts.map((p) => p.dx).reduce(min), closeTo(10, 0.01));
      }
    });

    test('la serpentine va de A à C en touchant les deux grands côtés', () {
      final pts = const Serpentine(boucles: 3, depuisA: true, main: Main.gauche).points(t);
      expect(pts.first, const Offset(10, 60));
      expect(pts.last.dy, closeTo(0, 0.01));
      expect(pts.map((p) => p.dx).reduce(max), closeTo(20, 0.1));
      expect(pts.map((p) => p.dx).reduce(min), closeTo(0, 0.1));
    });
  });

  group('Comparaison du dessin', () {
    final diagonale = const LigneLettres(['H', 'X', 'F'], '').points(t);
    final cercle = const Cercle(lettre: 'X', diametre: 20, main: Main.gauche).points(t);

    test('le tracé exact est réussi à 100 %', () {
      final r = comparerDessin(diagonale, diagonale);
      expect(r.reussi, isTrue);
      expect(r.score, 100);
    });

    test('un tracé à main levée un peu décalé est réussi', () {
      final r = comparerDessin(aMainLevee(diagonale, decalage: const Offset(1, -1)), diagonale);
      expect(r.reussi, isTrue);
    });

    test('la vitesse du doigt n’a pas d’importance (points irréguliers)', () {
      final irregulier = [...diagonale.take(5), ...diagonale.skip(5).where((p) => p.dy.round().isEven)];
      expect(comparerDessin(irregulier, diagonale).reussi, isTrue);
    });

    test('l’autre diagonale est refusée', () {
      final autre = const LigneLettres(['K', 'X', 'M'], '').points(t);
      expect(comparerDessin(autre, diagonale).reussi, isFalse);
    });

    test('la bonne forme dans le mauvais sens est refusée, avec un conseil sur le sens', () {
      final r = comparerDessin(diagonale.reversed.toList(), diagonale);
      expect(r.reussi, isFalse);
      expect(r.conseil, contains('sens'));
    });

    test('un cercle à la mauvaise main est refusé', () {
      final autreMain = const Cercle(lettre: 'X', diametre: 20, main: Main.droite).points(t);
      expect(comparerDessin(autreMain, cercle).reussi, isFalse);
    });

    test('un cercle trop petit est refusé', () {
      final volte = const Cercle(lettre: 'X', diametre: 8, main: Main.gauche).points(t);
      expect(comparerDessin(volte, cercle).reussi, isFalse);
    });

    test('un trait trop court est refusé', () {
      final r = comparerDessin(diagonale.take(6).toList(), diagonale);
      expect(r.reussi, isFalse);
      expect(r.score, 0);
    });
  });
}
