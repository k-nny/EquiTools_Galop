import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/fiche.dart';
import 'package:equitools_galop/domain/offre.dart';
import 'package:equitools_galop/domain/quota.dart';
import 'package:flutter_test/flutter_test.dart';

QuizTermine quiz(String galopId, DateTime le) =>
    QuizTermine(galopId: galopId, termineLe: le, bonnes: 10, total: 20);

Fiche fiche(int rang) => Fiche(
      id: 'f$rang',
      galopId: 'cavalier-1',
      domaine: Domaine.connaissanceCheval,
      titre: 'Fiche $rang',
      contenu: 'Contenu',
      rang: rang,
    );

void main() {
  final novembre = DateTime(2026, 11, 30, 14);

  group('Quota compté par le serveur', () {
    test('Gratuit : 1 quiz, Medium : 3, Premium : illimité', () {
      expect(Quota.quizRestantsDuMois(NiveauOffre.gratuit, 0), 1);
      expect(Quota.peutCommencer(NiveauOffre.gratuit, 1), isFalse);
      expect(Quota.quizRestantsDuMois(NiveauOffre.medium, 2), 1);
      expect(Quota.peutCommencer(NiveauOffre.medium, 3), isFalse);
      expect(Quota.quizRestantsDuMois(NiveauOffre.premium, 99), isNull);
      expect(Quota.peutCommencer(NiveauOffre.premium, 99), isTrue);
    });
  });

  group('Quiz par Galop et par mois', () {
    test('Gratuit : un quiz par Galop et par mois', () {
      final historique = [quiz('cavalier-1', DateTime(2026, 11, 2))];
      expect(Quota.quizRestants(NiveauOffre.gratuit, 'cavalier-1', novembre, historique), 0);
      expect(Quota.peutLancerQuiz(NiveauOffre.gratuit, 'cavalier-1', novembre, historique), isFalse);
    });

    test('Le quota d’un Galop ne touche pas les autres Galops', () {
      final historique = [quiz('cavalier-1', DateTime(2026, 11, 2))];
      expect(Quota.peutLancerQuiz(NiveauOffre.gratuit, 'cavalier-2', novembre, historique), isTrue);
    });

    test('Remise à zéro le 1er du mois', () {
      final historique = [quiz('cavalier-1', DateTime(2026, 10, 31, 23, 59))];
      expect(Quota.quizRestants(NiveauOffre.gratuit, 'cavalier-1', novembre, historique), 1);
      expect(
        Quota.quizRestants(NiveauOffre.gratuit, 'cavalier-1', DateTime(2026, 12, 1), [
          quiz('cavalier-1', DateTime(2026, 11, 30)),
        ]),
        1,
      );
    });

    test('Un quiz de novembre d’une autre année ne compte pas', () {
      final historique = [quiz('cavalier-1', DateTime(2025, 11, 10))];
      expect(Quota.quizRestants(NiveauOffre.gratuit, 'cavalier-1', novembre, historique), 1);
    });

    test('Medium : trois quiz par Galop et par mois', () {
      final historique = [
        quiz('cavalier-1', DateTime(2026, 11, 1)),
        quiz('cavalier-1', DateTime(2026, 11, 5)),
      ];
      expect(Quota.quizRestants(NiveauOffre.medium, 'cavalier-1', novembre, historique), 1);
      historique.add(quiz('cavalier-1', DateTime(2026, 11, 6)));
      expect(Quota.peutLancerQuiz(NiveauOffre.medium, 'cavalier-1', novembre, historique), isFalse);
    });

    test('Premium : illimité', () {
      final historique = List.generate(50, (i) => quiz('cavalier-1', DateTime(2026, 11, 1 + i % 28)));
      expect(Quota.quizRestants(NiveauOffre.premium, 'cavalier-1', novembre, historique), isNull);
      expect(Quota.peutLancerQuiz(NiveauOffre.premium, 'cavalier-1', novembre, historique), isTrue);
    });
  });

  group('Fiches', () {
    test('Gratuit : les 5 premières fiches', () {
      expect(Quota.ficheAccessible(NiveauOffre.gratuit, fiche(5)), isTrue);
      expect(Quota.ficheAccessible(NiveauOffre.gratuit, fiche(6)), isFalse);
    });

    test('Medium : les 12 premières fiches', () {
      expect(Quota.ficheAccessible(NiveauOffre.medium, fiche(12)), isTrue);
      expect(Quota.ficheAccessible(NiveauOffre.medium, fiche(13)), isFalse);
    });

    test('Premium : toutes les fiches', () {
      expect(Quota.ficheAccessible(NiveauOffre.premium, fiche(500)), isTrue);
    });

    test('Niveau minimum pour ouvrir une fiche', () {
      expect(NiveauOffre.niveauPourFiche(3), NiveauOffre.gratuit);
      expect(NiveauOffre.niveauPourFiche(6), NiveauOffre.medium);
      expect(NiveauOffre.niveauPourFiche(13), NiveauOffre.premium);
    });
  });
}
