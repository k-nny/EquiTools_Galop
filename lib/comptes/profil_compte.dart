import '../data/donnees_locales.dart';
import '../domain/offre.dart';

/// Compte EquiTools connecté (Firebase Auth, commun à toute la gamme).
class CompteConnecte {
  const CompteConnecte({required this.id, required this.email});

  final String id;
  final String? email;
}

/// Profil EquiTools Galop, document Firestore `galop_profils/{uid}`.
/// Le plan n'est écrit que par le webhook Stripe côté serveur : les règles
/// Firestore interdisent à l'app de le modifier.
class ProfilCompte {
  const ProfilCompte({
    required this.id,
    required this.pseudo,
    required this.plan,
    this.planFinLe,
    this.trancheAge,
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
    );
  }

  final String id;
  final String pseudo;
  final NiveauOffre plan;

  /// Fin de la période payée en cours (renouvelée automatiquement).
  final DateTime? planFinLe;
  final TrancheAge? trancheAge;
}

/// Erreur affichable telle quelle à l'utilisateur.
class ErreurCompte implements Exception {
  const ErreurCompte(this.message);

  final String message;

  @override
  String toString() => message;
}
