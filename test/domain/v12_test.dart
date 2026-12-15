import 'package:equitools_galop/domain/badges.dart';
import 'package:equitools_galop/domain/bloc_fiche.dart';
import 'package:equitools_galop/domain/cartes.dart';
import 'package:equitools_galop/domain/contenu_galop.dart';
import 'package:equitools_galop/domain/domaine.dart';
import 'package:equitools_galop/domain/galop.dart';
import 'package:equitools_galop/domain/question.dart';
import 'package:equitools_galop/features/quiz/resultat_ecran.dart';
import 'package:flutter_test/flutter_test.dart';

Question qcm(String id, {String? fiche}) => Question(
      id: id,
      galopId: 'cavalier-2',
      domaine: Domaine.connaissanceCheval,
      type: TypeQuestion.qcm,
      enonce: 'Énoncé $id',
      choix: const ['a', 'b', 'c', 'd'],
      bonneReponse: const [0],
      explication: 'Parce que a.',
      ficheId: fiche,
    );

void main() {
  test('Cartes : boîtes de Leitner et paquet du jour', () {
    final le = DateTime(2026, 12, 15);
    var e = const EtatCarte(boite: 0, prochainJour: '2026-12-15');
    e = e.apres(true, le);
    expect((e.boite, e.prochainJour), (1, '2026-12-16'));
    e = e.apres(true, le).apres(true, le);
    expect(e.boite, 3);
    e = e.apres(false, le);
    expect((e.boite, e.prochainJour, e.erreurs), (0, '2026-12-15', 1));

    const cartes = [
      Carte(id: 'a', recto: 'A', verso: 'a', galop: 1),
      Carte(id: 'b', recto: 'B', verso: 'b', galop: 1),
      Carte(id: 'c', recto: 'C', verso: 'c', galop: 1),
    ];
    final etats = {
      'a': const EtatCarte(boite: 2, prochainJour: '2026-12-20'),
      'b': const EtatCarte(boite: 1, prochainJour: '2026-12-14', erreurs: 3),
    };
    // b est due (et souvent ratée), c est nouvelle, a attend le 20.
    expect(paquetDuJour(cartes, etats, le).map((c) => c.id), ['b', 'c']);
  });

  test('Badges mérités', () {
    expect(
      badgesMerites(serie: 31, examens: 1, examenReussi: false, sansFaute: true, fichesLues: 12),
      {BadgeRevision.serie7, BadgeRevision.serie30, BadgeRevision.premierExamen, BadgeRevision.vingtSurVingt},
    );
  });

  test('Bilan : les fiches qui expliquent le plus d’erreurs d’abord', () {
    final ratees = [qcm('1', fiche: 'f-a'), qcm('2', fiche: 'f-b'), qcm('3', fiche: 'f-b'), qcm('4'), qcm('5', fiche: 'f-c')];
    expect(FichesARevoir.priorites(ratees, maximum: 2), ['f-b', 'f-a']);
  });

  test('Lecture à voix haute : sans les images, avec les encadrés', () {
    final texte = texteALire('Le pied', '## Vu de dessous\nLa **fourchette** amortit.\n\n[[schema:pied-dessous|Le pied]]\n\n> On cure chaque jour.');
    expect(texte, contains('Vu de dessous'));
    expect(texte, contains('La fourchette amortit'));
    expect(texte, contains('À retenir. On cure chaque jour'));
    expect(texte, isNot(contains('schema')));
  });

  test('Corrections en ligne : question corrigée, question ajoutée, entrée invalide ignorée', () {
    final contenu = ContenuGalop(galop: const Galop(2), versionProgramme: 'test', questions: [qcm('g2-x'), qcm('g2-y')], fiches: const []);
    final corrige = contenu.avecCorrections({
      'g2-x': {'enonce': 'Nouvel énoncé', 'explication': 'Nouvelle explication.'},
      'g2-y': {'choix': ['seule']}, // invalide : moins de deux réponses
      'g2-admin-1': {
        'nouvelle': true, 'domaine': 'soins_cheval', 'type': 'vrai_faux', 'enonce': 'Affirmation ajoutée.',
        'bonne_reponse': [1], 'explication': 'Faux, voici pourquoi.', 'difficulte': 1, 'statut': 'brouillon',
      },
      'g2-admin-2': {'nouvelle': true, 'type': 'inconnu'},
    });
    expect(corrige.questions.map((q) => q.id), ['g2-x', 'g2-y', 'g2-admin-1']);
    expect(corrige.questions[0].enonce, 'Nouvel énoncé');
    expect(corrige.questions[0].explication, 'Nouvelle explication.');
    expect(corrige.questions[1].choix, ['a', 'b', 'c', 'd']);
    expect(corrige.questions[2].type, TypeQuestion.vraiFaux);
  });
}
