#!/usr/bin/env python3
"""Vérifie la syntaxe des fichiers Dart sans Flutter (utile hors poste de dev).

Ne remplace pas `flutter analyze` : seules les erreurs de syntaxe sont vues,
pas les types ni les noms inconnus.
    pip install tree-sitter tree-sitter-language-pack
    python3 outils/verifier_syntaxe_dart.py
"""
import glob
import sys

import tree_sitter_language_pack as pack
from tree_sitter import Parser

parser = Parser(pack.get_language('dart'))
fautifs = 0
for chemin in sorted(glob.glob('lib/**/*.dart', recursive=True) + glob.glob('test/**/*.dart', recursive=True)):
    arbre = parser.parse(open(chemin, 'rb').read())
    if arbre.root_node.has_error:
        fautifs += 1
        pile = [arbre.root_node]
        while pile:
            n = pile.pop()
            if n.type == 'ERROR' or n.is_missing:
                print(f'{chemin}:{n.start_point[0] + 1} : erreur de syntaxe')
                break
            pile.extend(reversed(n.children))
print(f'{fautifs} fichier(s) avec une erreur de syntaxe')
sys.exit(1 if fautifs else 0)
