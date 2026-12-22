import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'profil_compte.dart';

/// Appels aux fonctions Vercel (dossier api/) : paiement Stripe, portail
/// d'abonnement, quota de quiz, suppression du compte. Le jeton Firebase prouve l'identité.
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
        'premium_a_vie' => 'Tu as le Premium à vie : il n’y a rien à payer.',
        'quota_atteint' => 'Tu as fait tes quiz du mois pour ce Galop.',
        'offre_insuffisante' => 'L’examen blanc est inclus dans les offres Medium et Premium.',
        'quiz_invalide' => 'Ce quiz ne peut pas être enregistré. Relance-le depuis l’accueil.',
        'prix_inconnu' => 'Ton paiement est bien enregistré, mais l’offre n’est pas reconnue. Écris-nous : nous l’activons à la main.',
        _ => 'Le serveur n’a pas pu traiter la demande. Réessaie plus tard.',
      };

  /// Relit l'abonnement dans Stripe et met le profil à jour (utile si le
  /// webhook n'est pas arrivé). Renvoie l'offre connue après coup.
  Future<String> synchroniser({required String jeton}) async {
    final json = await _post('/api/synchroniser', jeton);
    return (json['plan'] as String?) ?? 'gratuit';
  }

  /// Adresse de la page de paiement Stripe (ou du portail si déjà abonné).
  Future<Uri> paiement({required String jeton, required String niveau, required String periode}) async {
    final json = await _post('/api/checkout', jeton, {'niveau': niveau, 'periode': periode});
    return Uri.parse(json['url'] as String);
  }

  /// Portail Stripe : changer d'offre, résilier, factures. Avec [regler], la
  /// page de la facture refusée, pour la payer tout de suite.
  Future<Uri> portail({required String jeton, bool regler = false}) async {
    final json = await _post('/api/portail', jeton, {if (regler) 'regler': true});
    return Uri.parse(json['url'] as String);
  }

  /// Décompte un quiz du mois pour ce Galop (dès la première réponse).
  /// Renvoie le nombre de quiz restants (`null` : illimité). Lève une
  /// [ErreurCompte] si le quota est atteint.
  /// Le serveur crée aussi le quiz en cours ([periode] et [questions]),
  /// pour le reprendre sur n'importe quel appareil.
  Future<int?> commencerQuiz({
    required String jeton,
    required String galopId,
    required int periode,
    required List<String> questions,
    bool examen = false,
    bool chrono = false,
  }) async {
    final json = await _post('/api/quiz-commence', jeton, {
      'galopId': galopId,
      'periode': periode,
      'questions': questions,
      if (examen) 'examen': true,
      if (chrono) 'chrono': true,
    });
    return (json['restants'] as num?)?.toInt();
  }

  /// Statistiques anonymes de fin de quiz : pour chaque question, réussie
  /// ou non. Elles servent seulement à repérer les questions mal comprises.
  Future<void> envoyerStatistiques({
    required String jeton,
    required String galopId,
    required Map<String, bool> reponses,
  }) =>
      _post('/api/statistiques', jeton, {
        'galopId': galopId,
        'reponses': [for (final e in reponses.entries) {'id': e.key, 'correcte': e.value}],
      });

  /// Résilie l'abonnement, puis efface le profil et le compte.
  Future<void> supprimerCompte({required String jeton}) => _post('/api/supprimer-compte', jeton);
}
