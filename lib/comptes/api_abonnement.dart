import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'profil_compte.dart';

/// Appels aux fonctions Vercel (dossier api/) : paiement Stripe, portail
/// d'abonnement, suppression des données Galop. Le jeton Firebase prouve l'identité.
class ApiAbonnement {
  ApiAbonnement({http.Client? client, Uri? base})
      : _client = client ?? http.Client(),
        _base = base ?? urlSite;

  final http.Client _client;
  final Uri? _base;

  Future<Map<String, dynamic>> _post(String chemin, String jeton, [Map<String, Object?>? corps]) async {
    final base = _base;
    if (base == null) {
      throw const ErreurCompte('Le site EquiTools Galop n’est pas configuré dans cette version.');
    }
    final http.Response reponse;
    try {
      reponse = await _client.post(
        base.resolve(chemin),
        headers: {
          'Authorization': 'Bearer $jeton',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(corps ?? const {}),
      );
    } catch (_) {
      throw const ErreurCompte('Pas de connexion au serveur. Réessaie dans un instant.');
    }
    Map<String, dynamic> json;
    try {
      json = jsonDecode(reponse.body) as Map<String, dynamic>;
    } catch (_) {
      json = const {};
    }
    if (reponse.statusCode != 200) throw ErreurCompte(_message(json['erreur'] as String?));
    return json;
  }

  static String _message(String? code) => switch (code) {
        'non_connecte' => 'Ta session a expiré : reconnecte-toi.',
        'aucun_abonnement' => 'Tu n’as pas d’abonnement en cours.',
        'offre_inconnue' => 'Cette offre n’existe pas.',
        'prix_non_configure' => 'Cette offre n’est pas encore disponible.',
        _ => 'Le serveur n’a pas pu traiter la demande. Réessaie plus tard.',
      };

  /// Adresse de la page de paiement Stripe (ou du portail si déjà abonné).
  Future<Uri> paiement({required String jeton, required String niveau, required String periode}) async {
    final json = await _post('/api/checkout', jeton, {'niveau': niveau, 'periode': periode});
    return Uri.parse(json['url'] as String);
  }

  /// Portail Stripe : changer d'offre, résilier, factures.
  Future<Uri> portail({required String jeton}) async {
    final json = await _post('/api/portail', jeton);
    return Uri.parse(json['url'] as String);
  }

  /// Résilie l'abonnement et efface le profil Galop (le compte EquiTools,
  /// commun à Dressage et au GPS, est conservé).
  Future<void> supprimerDonnees({required String jeton}) => _post('/api/supprimer-donnees', jeton);
}
