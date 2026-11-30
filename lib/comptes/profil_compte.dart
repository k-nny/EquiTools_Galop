import '../data/donnees_locales.dart';
import '../domain/offre.dart';

/// Compte connecté (session Supabase).
class CompteConnecte {
  const CompteConnecte({required this.id, required this.email, required this.jeton});

  final String id;
  final String? email;

  /// Jeton d'accès, envoyé à l'API Stripe pour prouver qui paie.
  final String jeton;
}

/// Profil lu dans la table `profils`. Le plan n'est modifiable que par le
/// webhook Stripe côté serveur : l'app ne fait que le lire.
class ProfilCompte {
  const ProfilCompte({
    required this.id,
    required this.pseudo,
    required this.plan,
    this.planFinLe,
    this.trancheAge,
  });

  factory ProfilCompte.depuisLigne(Map<String, dynamic> ligne) {
    final planTexte = ligne['plan'] as String?;
    final fin = ligne['plan_fin_le'] as String?;
    return ProfilCompte(
      id: ligne['id'] as String,
      pseudo: (ligne['pseudo'] as String?) ?? 'Cavalier',
      plan: NiveauOffre.values.firstWhere(
        (n) => n.name == planTexte,
        orElse: () => NiveauOffre.gratuit,
      ),
      planFinLe: fin == null ? null : DateTime.tryParse(fin),
      trancheAge: TrancheAge.depuisCode(ligne['tranche_age']),
    );
  }

  final String id;
  final String pseudo;
  final NiveauOffre plan;

  /// Fin de la période payée en cours (renouvelée automatiquement).
  final DateTime? planFinLe;
  final TrancheAge? trancheAge;
}

/// Résultat d'une inscription : Supabase peut demander de confirmer
/// l'adresse e-mail avant d'ouvrir la session.
enum ResultatInscription { connecte, confirmationEnvoyee }

/// Erreur affichable telle quelle à l'utilisateur.
class ErreurCompte implements Exception {
  const ErreurCompte(this.message);

  final String message;

  @override
  String toString() => message;
}
