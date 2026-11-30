import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/donnees_locales.dart';
import 'config.dart';
import 'profil_compte.dart';

/// Comptes EquiTools Galop. Une implémentation Supabase pour l'app, une
/// implémentation « absente » quand les comptes ne sont pas configurés
/// (tests, builds sans clés).
abstract interface class ServiceCompte {
  bool get disponible;

  CompteConnecte? get actuel;

  Stream<CompteConnecte?> get changements;

  /// Émet quand l'utilisateur revient d'un lien « mot de passe oublié ».
  Stream<void> get recuperationMotDePasse;

  Future<ResultatInscription> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  });

  Future<void> connecter({required String email, required String motDePasse});

  Future<void> envoyerReinitialisation(String email);

  Future<void> changerMotDePasse(String motDePasse);

  Future<void> deconnecter();

  Future<ProfilCompte?> lireProfil();
}

class ServiceCompteAbsent implements ServiceCompte {
  const ServiceCompteAbsent();

  static const _message = 'Les comptes ne sont pas encore activés sur cette version.';

  @override
  bool get disponible => false;

  @override
  CompteConnecte? get actuel => null;

  @override
  Stream<CompteConnecte?> get changements => Stream.value(null);

  @override
  Stream<void> get recuperationMotDePasse => const Stream.empty();

  @override
  Future<ResultatInscription> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) =>
      Future.error(const ErreurCompte(_message));

  @override
  Future<void> connecter({required String email, required String motDePasse}) =>
      Future.error(const ErreurCompte(_message));

  @override
  Future<void> envoyerReinitialisation(String email) => Future.error(const ErreurCompte(_message));

  @override
  Future<void> changerMotDePasse(String motDePasse) => Future.error(const ErreurCompte(_message));

  @override
  Future<void> deconnecter() async {}

  @override
  Future<ProfilCompte?> lireProfil() async => null;
}

class ServiceCompteSupabase implements ServiceCompte {
  ServiceCompteSupabase(this._client);

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  static CompteConnecte? _depuisSession(Session? session) {
    if (session == null) return null;
    return CompteConnecte(id: session.user.id, email: session.user.email, jeton: session.accessToken);
  }

  String? get _redirection => urlSite?.toString();

  @override
  bool get disponible => true;

  @override
  CompteConnecte? get actuel => _depuisSession(_auth.currentSession);

  @override
  Stream<CompteConnecte?> get changements => _auth.onAuthStateChange.map((e) => _depuisSession(e.session));

  @override
  Stream<void> get recuperationMotDePasse =>
      _auth.onAuthStateChange.where((e) => e.event == AuthChangeEvent.passwordRecovery).map<void>((_) {});

  Future<T> _traduire<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthException catch (e) {
      throw ErreurCompte(_messageAuth(e.message));
    } on PostgrestException catch (e) {
      throw ErreurCompte('Erreur du serveur : ${e.message}');
    }
  }

  static String _messageAuth(String message) {
    final m = message.toLowerCase();
    if (m.contains('invalid login')) return 'Adresse e-mail ou mot de passe incorrect.';
    if (m.contains('already registered')) return 'Un compte existe déjà avec cette adresse.';
    if (m.contains('email not confirmed')) {
      return 'Confirme d’abord ton adresse avec le lien reçu par e-mail.';
    }
    if (m.contains('password')) return 'Mot de passe refusé : 8 caractères minimum.';
    return message;
  }

  @override
  Future<ResultatInscription> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) {
    return _traduire(() async {
      final reponse = await _auth.signUp(
        email: email.trim(),
        password: motDePasse,
        emailRedirectTo: _redirection,
        data: {
          'pseudo': pseudo.trim(),
          'tranche_age': trancheAge.code,
          'consentement_parent': consentementParent ? 'true' : 'false',
        },
      );
      return reponse.session == null
          ? ResultatInscription.confirmationEnvoyee
          : ResultatInscription.connecte;
    });
  }

  @override
  Future<void> connecter({required String email, required String motDePasse}) {
    return _traduire(() => _auth.signInWithPassword(email: email.trim(), password: motDePasse));
  }

  @override
  Future<void> envoyerReinitialisation(String email) {
    return _traduire(() => _auth.resetPasswordForEmail(email.trim(), redirectTo: _redirection));
  }

  @override
  Future<void> changerMotDePasse(String motDePasse) {
    return _traduire(() => _auth.updateUser(UserAttributes(password: motDePasse)));
  }

  @override
  Future<void> deconnecter() => _traduire(() => _auth.signOut());

  @override
  Future<ProfilCompte?> lireProfil() {
    final compte = actuel;
    if (compte == null) return Future.value(null);
    return _traduire(() async {
      final ligne = await _client
          .from('profils')
          .select('id, pseudo, plan, plan_fin_le, tranche_age')
          .eq('id', compte.id)
          .maybeSingle();
      return ligne == null ? null : ProfilCompte.depuisLigne(ligne);
    });
  }
}
