import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'donnees_locales.dart';

/// Clé-valeur minimal, pour pouvoir tester sans SharedPreferences.
abstract interface class Stockage {
  String? lire(String cle);
  Future<void> ecrire(String cle, String valeur);
}

class StockageMemoire implements Stockage {
  StockageMemoire([Map<String, String>? initial]) : valeurs = {...?initial};

  final Map<String, String> valeurs;

  @override
  String? lire(String cle) => valeurs[cle];

  @override
  Future<void> ecrire(String cle, String valeur) async => valeurs[cle] = valeur;
}

class StockagePreferences implements Stockage {
  StockagePreferences(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? lire(String cle) => _prefs.getString(cle);

  @override
  Future<void> ecrire(String cle, String valeur) => _prefs.setString(cle, valeur);
}

/// Garde les données locales en mémoire et les réécrit à chaque changement.
class DepotLocal {
  DepotLocal(this._stockage) : _donnees = _charger(_stockage);

  static const cle = 'equitools_galop.donnees';

  final Stockage _stockage;
  DonneesLocales _donnees;

  DonneesLocales get donnees => _donnees;

  static DonneesLocales _charger(Stockage stockage) {
    final texte = stockage.lire(cle);
    if (texte == null) return const DonneesLocales();
    try {
      return DonneesLocales.fromJson(jsonDecode(texte) as Map<String, dynamic>);
    } catch (_) {
      // Données illisibles (format ancien ou abîmé) : on repart à zéro
      // plutôt que d'empêcher l'app de démarrer.
      return const DonneesLocales();
    }
  }

  DonneesLocales modifier(DonneesLocales Function(DonneesLocales) changement) {
    _donnees = changement(_donnees);
    _stockage.ecrire(cle, jsonEncode(_donnees.toJson()));
    return _donnees;
  }

  /// Sauvegarde de toute la progression, à copier vers un autre appareil.
  String exporter(DateTime le) => jsonEncode({
        'application': 'equitools_galop',
        'export': 1,
        'le': le.toIso8601String(),
        'donnees': _donnees.toJson(),
      });

  /// Lit une sauvegarde faite avec [exporter]. Lève une [FormatException]
  /// si le texte n'en est pas une.
  static DonneesLocales lireExport(String texte) {
    final Object? json;
    try {
      json = jsonDecode(texte.trim());
    } on FormatException {
      throw const FormatException('Ce texte n’est pas une sauvegarde EquiTools Galop.');
    }
    if (json is! Map || json['application'] != 'equitools_galop' || json['donnees'] is! Map) {
      throw const FormatException('Ce texte n’est pas une sauvegarde EquiTools Galop.');
    }
    try {
      return DonneesLocales.fromJson(Map<String, dynamic>.from(json['donnees'] as Map));
    } catch (_) {
      throw const FormatException('La sauvegarde est abîmée ou incomplète.');
    }
  }

  /// Remplace toute la progression (import d'une sauvegarde).
  DonneesLocales remplacer(DonneesLocales nouvelles) => modifier((_) => nouvelles);
}
