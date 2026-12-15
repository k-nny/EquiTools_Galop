import 'package:equitools_galop/domain/bloc_fiche.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Intertitre collé au bloc suivant, liste, encadrés, paragraphe', () {
    final blocs = decouperFiche(
      'Intro **en gras**.\n\n'
      '## Titre\n- un\n- deux\n\n'
      '> Retiens ceci.\n> - point\n\n'
      '! Attention aux postérieurs.\n\n'
      'Fin.',
    );
    expect(blocs.map((b) => b.type).toList(), [
      TypeBloc.paragraphe,
      TypeBloc.intertitre,
      TypeBloc.liste,
      TypeBloc.retenir,
      TypeBloc.securite,
      TypeBloc.paragraphe,
    ]);
    expect(blocs[1].texte, 'Titre');
    expect(blocs[2].lignes, ['un', 'deux']);
    expect(blocs[3].lignes, ['Retiens ceci.', '- point']);
    expect(blocs[4].lignes, ['Attention aux postérieurs.']);
  });

  test('Étapes numérotées', () {
    final blocs = decouperFiche('## Seller\n1. Poser le tapis.\n2. Poser la selle.\n10. Sangler.');
    expect(blocs.map((b) => b.type).toList(), [TypeBloc.intertitre, TypeBloc.etapes]);
    expect(blocs[1].lignes, ['Poser le tapis.', 'Poser la selle.', 'Sangler.']);
  });

  test('Paragraphe suivi d\'une liste sans ligne vide', () {
    final blocs = decouperFiche('On change :\n- à chaque main ;\n- en extérieur.\nPuis on repart.');
    expect(blocs.map((b) => b.type).toList(), [TypeBloc.paragraphe, TypeBloc.liste, TypeBloc.paragraphe]);
    expect(blocs[1].lignes, ['à chaque main ;', 'en extérieur.']);
  });

  test('Schéma et carrière', () {
    final blocs = decouperFiche('Voici :\n[[schema:pied-parties|Le pied vu de dessous]]\n\n[[carriere:20x40]]');
    expect(blocs.map((b) => b.type).toList(), [TypeBloc.paragraphe, TypeBloc.schema, TypeBloc.carriere]);
    expect(blocs[1].lignes, ['pied-parties', 'Le pied vu de dessous']);
    expect(blocs[2].lignes, ['20x40', '']);
  });

  test('Gras', () {
    final s = segmentsGras('a **b** c');
    expect(s.map((x) => x.texte).toList(), ['a ', 'b', ' c']);
    expect(s.map((x) => x.gras).toList(), [false, true, false]);
    expect(sansMarques('un **deux** trois'), 'un deux trois');
    // Un ** isolé reste tel quel.
    expect(sansMarques('x ** y'), 'x ** y');
  });
}
