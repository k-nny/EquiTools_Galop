import 'dart:convert';
import 'dart:io';

import 'package:equitools_galop/domain/bloc_fiche.dart';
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
      .where((f) => RegExp(r'galop\d\.json$').hasMatch(f.path))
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

      test('Les fiches sont riches : longueur, intertitres, encadré « À retenir »', () {
        for (final f in contenu.fiches) {
          final blocs = decouperFiche(f.contenu);
          final texte = sansMarques(f.contenu);
          expect(texte.length, greaterThanOrEqualTo(1300), reason: '${f.id} trop courte');
          expect(
            blocs.where((b) => b.type == TypeBloc.intertitre).length,
            greaterThanOrEqualTo(2),
            reason: '${f.id} : moins de 2 intertitres',
          );
          expect(blocs.any((b) => b.type == TypeBloc.retenir), isTrue, reason: '${f.id} : pas d\'encadré À retenir');
          expect('**'.allMatches(f.contenu).length.isEven, isTrue, reason: '${f.id} : ** non fermé');
        }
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

      // Les QCM ne doivent pas se résoudre par élimination : la bonne réponse
      // ne se repère pas à sa longueur (même règle que
      // outils/verifier_longueurs.py).
      test('La bonne réponse ne se devine pas à sa longueur', () {
        for (final q in contenu.questions.where((q) => q.type == TypeQuestion.qcm)) {
          final bonne = q.choix[q.bonneReponse.first].length;
          final leurres = [
            for (var i = 0; i < q.choix.length; i++)
              if (!q.bonneReponse.contains(i)) q.choix[i].length,
          ];
          final plusLong = leurres.reduce((a, b) => a > b ? a : b);
          final moyenne = leurres.reduce((a, b) => a + b) / leurres.length;
          final seRepere = bonne > plusLong && bonne >= 1.4 * moyenne && bonne - moyenne >= 12;
          expect(seRepere, isFalse, reason: '${q.id} : bonne réponse de $bonne caractères, leurres de ${moyenne.round()} en moyenne');
        }
      });

      test('La bonne réponse n’est pas le plus souvent la plus longue', () {
        final qcm = contenu.questions.where((q) => q.type == TypeQuestion.qcm).toList();
        final plusLongue = qcm.where((q) {
          final bonne = q.choix[q.bonneReponse.first].length;
          return q.choix.every((c) => c.length <= bonne);
        }).length;
        expect(plusLongue / qcm.length, lessThan(0.45));
      });

      test('Les images citées existent (questions et fiches)', () {
        bool existe(String nom) => nom.startsWith('photo-')
            ? File('assets/photos/$nom.jpg').existsSync()
            : File('assets/schemas/$nom.png').existsSync();
        for (final q in contenu.questions) {
          final ill = q.illustration;
          if (ill != null) expect(existe(ill.schema), isTrue, reason: '${q.id} : ${ill.schema}');
        }
        for (final f in contenu.fiches) {
          for (final b in decouperFiche(f.contenu).where((b) => b.type == TypeBloc.schema)) {
            expect(existe(b.lignes[0]), isTrue, reason: '${f.id} : ${b.lignes[0]}');
          }
        }
      });

      test('Les questions de zone ont des zones dans le schéma', () {
        for (final q in contenu.questions.where((q) => q.estZone)) {
          expect(q.zones.length, q.choix.length, reason: q.id);
          expect(q.bonneReponse.single, lessThan(q.zones.length), reason: q.id);
          for (final z in q.zones) {
            expect(z.x >= 0 && z.x <= 1 && z.y >= 0 && z.y <= 1, isTrue, reason: q.id);
            expect(z.estPartie ? z.polygones.every((p) => p.length >= 3) : z.rayon > 0, isTrue, reason: q.id);
          }
          // Le centre de chaque zone est bien reconnu comme cette zone
          // (aucune partie voisine ne la recouvre à cet endroit).
          final rapport = q.illustration!.schema == 'cheval' ? 760 / 1000 : 1.0;
          for (var i = 0; i < q.zones.length; i++) {
            expect(q.zoneTouchee(q.zones[i].x, q.zones[i].y, rapport: rapport), i, reason: '${q.id} : ${q.choix[i]}');
          }
        }
      });

      test('Chaque question liée à une fiche pointe vers une fiche du Galop', () {
        final ids = {for (final f in contenu.fiches) f.id};
        for (final q in contenu.questions.where((q) => q.ficheId != null)) {
          expect(ids, contains(q.ficheId), reason: q.id);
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

  test('Le lexique : mots uniques, fiches existantes', () {
    final mots = (jsonDecode(File('assets/contenu/lexique.json').readAsStringSync()) as Map)['mots'] as List;
    expect(mots.length, greaterThanOrEqualTo(100));
    final fiches = <String>{
      for (final f in fichiers)
        for (final fiche in ((jsonDecode(f.readAsStringSync()) as Map)['fiches'] as List)) (fiche as Map)['id'] as String,
    };
    final vus = <String>{};
    for (final m in mots.cast<Map<String, dynamic>>()) {
      expect(vus.add(m['mot'] as String), isTrue, reason: '${m['mot']} en double');
      expect((m['definition'] as String).length, greaterThan(10));
      if (m['fiche'] != null) expect(fiches, contains(m['fiche']), reason: '${m['mot']}');
    }
  });
}
