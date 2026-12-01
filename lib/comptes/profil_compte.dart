import '../data/donnees_locales.dart';
import '../domain/offre.dart';

/// Compte EquiTools Galop connecté (Firebase Auth, projet propre à Galop).
class CompteConnecte {
  const CompteConnecte({required this.id, required this.email});

  final String id;
  final String? email;
}

/// Profil EquiTools Galop, document Firestore `profils/{uid}`.
/// Le plan n'est écrit que par le webhook Stripe côté serveur : les règles
/// Firestore interdisent à l'app de le modifier.
class ProfilCompte {
  const ProfilCompte({
    required this.id,
    required this.pseudo,
    required this.plan,
    this.planFinLe,
    this.trancheAge,
    this.quotas = const {},
    this.vie = false,
  });

  factory ProfilCompte.depuisDocument(String id, Map<String, dynamic> donnees) {
    final planTexte = donnees['plan'];
    final fin = donnees['planFinLe'];
    return ProfilCompte(
      id: id,
      pseudo: (donnees['pseudo'] as String?) ?? 'Cavalier',
      plan: NiveauOffre.values.firstWhere(
        (n) => n.name == planTexte,
        orElse: () => NiveauOffre.gratuit,
      ),
      planFinLe: fin is String ? DateTime.tryParse(fin) : null,
      trancheAge: TrancheAge.depuisCode(donnees['trancheAge']),
      quotas: _lireQuotas(donnees['quotas']),
      vie: donnees['vie'] == true,
    );
  }

  static Map<String, Map<String, int>> _lireQuotas(Object? brut) {
    if (brut is! Map) return const {};
    return {
      for (final MapEntry(:key, :value) in brut.entries)
        if (key is String && value is Map)
          key: {
            for (final MapEntry(key: galop, value: n) in value.entries)
              if (galop is String && n is num) galop: n.toInt(),
          },
    };
  }

  final String id;
  final String pseudo;
  final NiveauOffre plan;

  /// Fin de la période payée en cours (renouvelée automatiquement).
  final DateTime? planFinLe;
  final TrancheAge? trancheAge;

  /// Quiz commencés, par mois (« 2026-12 ») puis par Galop. Écrit par le
  /// serveur seulement (/api/quiz-commence) : l'app ne peut pas le modifier.
  final Map<String, Map<String, int>> quotas;

  /// Premium à vie, accordé par l'administrateur (sans abonnement).
  final bool vie;

  /// Offre en vigueur : Premium si le Premium à vie est accordé, sinon
  /// celle de l'abonnement ([plan], écrit par le webhook Stripe).
  NiveauOffre get niveau => vie ? NiveauOffre.premium : plan;

  /// Quiz déjà commencés ce mois-ci pour ce Galop.
  int quizUtilises(String galopId, DateTime maintenant) => quotas[cleMois(maintenant)]?[galopId] ?? 0;
}

/// Clé du mois, au même format que le serveur : « 2026-12 ».
String cleMois(DateTime date) => '${date.year}-${date.month.toString().padLeft(2, '0')}';

/// Erreur affichable telle quelle à l'utilisateur.
class ErreurCompte implements Exception {
  const ErreurCompte(this.message);

  final String message;

  @override
  String toString() => message;
}
