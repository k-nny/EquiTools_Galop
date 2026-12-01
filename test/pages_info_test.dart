import 'dart:io';

import 'package:equitools_galop/features/infos/pages_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chaque page du menu Informations existe dans web/', () {
    for (final (fichier, _) in pagesInfo) {
      expect(File('web/$fichier').existsSync(), isTrue, reason: '$fichier manquant : lancer outils/pages/generer_pages.py');
    }
    expect(File('web/suppression-compte.html').existsSync(), isTrue);
  });
}
