import 'dart:convert';
import 'dart:io';

import 'package:equitools_galop/domain/contenu_galop.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vérifie chaque fichier de contenu : il casse la CI au lieu de casser
/// l'app si une question est mal saisie.
void main() {
  final fichiers = Directory('assets/contenu')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('Au moins un fichier de contenu', () {
    expect(fichiers, isNotEmpty);
  });

  for (final fichier in fichiers) {
    group(fichier.path, () {
      late ContenuGalop contenu;

      setUpAll(() {
        contenu = ContenuGalop.fromJson(
          jsonDecode(fichier.readAsStringSync()) as Map<String, dynamic>,
        );
      });

      test('Le nom du fichier correspond au Galop', () {
        expect(fichier.uri.pathSegments.last, 'galop${contenu.galop.niveau}.json');
      });

      test('Les identifiants commencent par le préfixe du Galop', () {
        final prefixe = 'g${contenu.galop.niveau}-';
        for (final q in contenu.questions) {
          expect(q.id, startsWith(prefixe));
        }
        for (final f in contenu.fiches) {
          expect(f.id, startsWith(prefixe));
        }
      });

      test('Les rangs de fiches se suivent à partir de 1', () {
        expect(
          contenu.fiches.map((f) => f.rang).toList(),
          List.generate(contenu.fiches.length, (i) => i + 1),
        );
      });

      test('Les questions couvrent au moins trois domaines', () {
        final domaines = contenu.questions.map((q) => q.domaine).toSet();
        expect(domaines.length, greaterThanOrEqualTo(3));
        expect(Domaine.values, containsAll(domaines));
      });

      test('Les questions de figure ont un schéma', () {
        for (final q in contenu.questions.where((q) => q.type == TypeQuestion.figure)) {
          expect(q.figure, isNotNull, reason: q.id);
        }
      });

      test('Assez de questions pour renouveler les quiz', () {
        // Au moins 30 questions : deux quiz de 20 à la suite se renouvellent.
        expect(contenu.questions.length, greaterThanOrEqualTo(30));
      });

      test('Chaque QCM a au moins 4 réponses possibles', () {
        for (final q in contenu.questions.where((q) => q.type == TypeQuestion.qcm || q.type == TypeQuestion.figure)) {
          expect(q.choix.length, greaterThanOrEqualTo(4), reason: q.id);
        }
      });

      test('Identifiants sans accent ni espace', () {
        for (final q in contenu.questions) {
          expect(RegExp(r'^[a-z0-9-]+$').hasMatch(q.id), isTrue, reason: q.id);
        }
      });

      test('Aucun choix en double dans une question', () {
        for (final q in contenu.questions) {
          expect(q.choix.toSet().length, q.choix.length, reason: q.id);
        }
      });
    });
  }
}
