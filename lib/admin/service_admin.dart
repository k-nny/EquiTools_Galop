import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../comptes/config.dart';
import '../state/providers.dart';

/// Erreur renvoyée par l'API d'administration.
class ErreurAdmin implements Exception {
  const ErreurAdmin(this.message, {this.code});

  final String message;

  /// Code du serveur (ex. « limite »), s'il y en a un.
  final String? code;

  @override
  String toString() => message;
}

/// Appels à /api/admin (comme dans EquiTools Dressage). Le serveur vérifie
/// à chaque appel que le compte est administrateur (ADMIN_UIDS) : l'app ne
/// fait qu'afficher ou non l'écran.
class ServiceAdmin {
  ServiceAdmin(this._jeton, {http.Client? client, Uri? base})
      : _client = client ?? http.Client(),
        _base = base ?? urlSite;

  final Future<String> Function() _jeton;
  final http.Client _client;
  final Uri? _base;

  Future<Map<String, dynamic>> appeler(Map<String, Object?> corps) async {
    final base = _base;
    if (base == null) throw const ErreurAdmin('Le site n’est pas configuré dans cette version.');
    final String jeton;
    try {
      jeton = await _jeton();
    } catch (_) {
      throw const ErreurAdmin('Connexion requise.');
    }
    final http.Response reponse;
    try {
      reponse = await _client
          .post(
            base.resolve('/api/admin'),
            headers: {'Authorization': 'Bearer $jeton', 'Content-Type': 'application/json'},
            body: jsonEncode(corps),
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw const ErreurAdmin('Impossible de joindre le serveur. Vérifie ta connexion.');
    }
    Map<String, dynamic> donnees = const {};
    try {
      donnees = jsonDecode(reponse.body) as Map<String, dynamic>;
    } catch (_) {}
    if (reponse.statusCode != 200) {
      throw ErreurAdmin(
        (donnees['message'] as String?) ?? 'L’opération a échoué. Réessaie dans un instant.',
        code: donnees['erreur'] as String?,
      );
    }
    return donnees;
  }
}

final serviceAdminProvider = Provider<ServiceAdmin>(
  (ref) => ServiceAdmin(() => ref.read(serviceCompteProvider).jeton()),
);

/// Le compte connecté est-il administrateur ? (non en cas de doute.)
final estAdminProvider = FutureProvider<bool>((ref) async {
  final compte = ref.watch(compteProvider).valueOrNull;
  if (compte == null) return false;
  try {
    final reponse = await ref.read(serviceAdminProvider).appeler({'action': 'moi'});
    return reponse['admin'] == true;
  } catch (_) {
    return false;
  }
});
