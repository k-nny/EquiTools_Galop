import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/contenu_galop.dart';
import '../domain/galop.dart';
import '../domain/lexique.dart';

/// Source du contenu pédagogique. Pour l'instant : fichiers JSON embarqués dans
/// l'app. Un lot suivant pourra ajouter un contenu en ligne, avec ces fichiers en secours
/// hors ligne.
abstract interface class DepotContenu {
  /// `null` si le Galop n'a pas encore de contenu.
  Future<ContenuGalop?> charger(Galop galop);

  /// Vocabulaire équestre ; vide s'il n'y a pas de lexique.
  Future<List<MotLexique>> chargerLexique();
}

class DepotContenuAssets implements DepotContenu {
  DepotContenuAssets({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<int, ContenuGalop?> _cache = {};

  static String cheminPour(Galop galop) => 'assets/contenu/galop${galop.niveau}.json';

  @override
  Future<ContenuGalop?> charger(Galop galop) async {
    if (_cache.containsKey(galop.niveau)) return _cache[galop.niveau];
    String texte;
    try {
      texte = await _bundle.loadString(cheminPour(galop));
    } catch (_) {
      // Fichier absent (FlutterError « Unable to load asset ») :
      // ce Galop n'a pas encore de contenu. La lecture du JSON, elle,
      // reste hors du try pour qu'une erreur de saisie se voie.
      _cache[galop.niveau] = null;
      return null;
    }
    final contenu = ContenuGalop.fromJson(jsonDecode(texte) as Map<String, dynamic>);
    _cache[galop.niveau] = contenu;
    return contenu;
  }

  List<MotLexique>? _lexique;

  @override
  Future<List<MotLexique>> chargerLexique() async {
    final deja = _lexique;
    if (deja != null) return deja;
    String texte;
    try {
      texte = await _bundle.loadString('assets/contenu/lexique.json');
    } catch (_) {
      return const [];
    }
    final mots = [
      for (final e in (jsonDecode(texte) as Map<String, dynamic>)['mots'] as List)
        MotLexique.fromJson(e as Map<String, dynamic>),
    ]..sort((a, b) => a.mot.toLowerCase().compareTo(b.mot.toLowerCase()));
    return _lexique = mots;
  }
}
