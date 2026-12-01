import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/donnees_locales.dart';
import 'profil_compte.dart';

/// Comptes EquiTools Galop. Une implémentation Firebase pour l'app, une
/// implémentation « absente » quand Firebase n'est pas configuré
/// (tests, builds sans configuration).
abstract interface class ServiceCompte {
  bool get disponible;

  CompteConnecte? get actuel;

  Stream<CompteConnecte?> get changements;

  /// Profil Galop du compte connecté, mis à jour en direct.
  Stream<ProfilCompte?> profil(String uid);

  /// Jeton d'identité, envoyé à l'API Stripe pour prouver qui paie.
  Future<String> jeton();

  Future<void> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  });

  /// Connexion avec un compte EquiTools existant (créé dans Galop, Dressage
  /// ou le GPS). Crée le profil Galop s'il n'existe pas encore.
  Future<void> connecter({
    required String email,
    required String motDePasse,
    required TrancheAge trancheAge,
  });

  Future<void> envoyerReinitialisation(String email);

  Future<void> deconnecter();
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
  Stream<ProfilCompte?> profil(String uid) => Stream.value(null);

  @override
  Future<String> jeton() => Future.error(const ErreurCompte(_message));

  @override
  Future<void> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) =>
      Future.error(const ErreurCompte(_message));

  @override
  Future<void> connecter({
    required String email,
    required String motDePasse,
    required TrancheAge trancheAge,
  }) =>
      Future.error(const ErreurCompte(_message));

  @override
  Future<void> envoyerReinitialisation(String email) => Future.error(const ErreurCompte(_message));

  @override
  Future<void> deconnecter() async {}
}

class ServiceCompteFirebase implements ServiceCompte {
  ServiceCompteFirebase({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  /// Une collection par app de la gamme, dans le projet Firebase commun.
  static const collection = 'galop_profils';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _doc(String uid) => _firestore.collection(collection).doc(uid);

  static CompteConnecte? _depuisUtilisateur(User? u) =>
      u == null ? null : CompteConnecte(id: u.uid, email: u.email);

  @override
  bool get disponible => true;

  @override
  CompteConnecte? get actuel => _depuisUtilisateur(_auth.currentUser);

  @override
  Stream<CompteConnecte?> get changements => _auth.authStateChanges().map(_depuisUtilisateur);

  @override
  Stream<ProfilCompte?> profil(String uid) => _doc(uid).snapshots().map((s) {
        final donnees = s.data();
        return donnees == null ? null : ProfilCompte.depuisDocument(s.id, donnees);
      });

  @override
  Future<String> jeton() async {
    final utilisateur = _auth.currentUser;
    if (utilisateur == null) throw const ErreurCompte('Connecte-toi d’abord.');
    final jeton = await utilisateur.getIdToken();
    if (jeton == null) throw const ErreurCompte('Ta session a expiré : reconnecte-toi.');
    return jeton;
  }

  Future<T> _traduire<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw ErreurCompte(_messageAuth(e.code));
    } on FirebaseException catch (e) {
      throw ErreurCompte('Erreur du serveur (${e.code}). Réessaie plus tard.');
    }
  }

  static String _messageAuth(String code) => switch (code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' =>
          'Adresse e-mail ou mot de passe incorrect.',
        'email-already-in-use' =>
          'Un compte EquiTools existe déjà avec cette adresse : connecte-toi avec le même mot de passe.',
        'weak-password' => 'Mot de passe trop faible : 8 caractères minimum.',
        'invalid-email' => 'Adresse e-mail invalide.',
        'too-many-requests' => 'Trop d’essais. Patiente quelques minutes.',
        'network-request-failed' => 'Pas de connexion internet.',
        _ => 'Connexion impossible ($code).',
      };

  Future<void> _creerProfilSiAbsent(
    String uid, {
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) async {
    final doc = _doc(uid);
    if ((await doc.get()).exists) return;
    final p = pseudo.trim();
    await doc.set({
      'pseudo': p.length >= 2 && p.length <= 30 ? p : 'Cavalier',
      'trancheAge': trancheAge.code,
      'consentementParent': consentementParent,
      'plan': 'gratuit',
      'creeLe': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) {
    return _traduire(() async {
      final identifiants = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: motDePasse,
      );
      final utilisateur = identifiants.user!;
      await _creerProfilSiAbsent(
        utilisateur.uid,
        pseudo: pseudo,
        trancheAge: trancheAge,
        consentementParent: consentementParent,
      );
      await utilisateur.sendEmailVerification();
    });
  }

  @override
  Future<void> connecter({
    required String email,
    required String motDePasse,
    required TrancheAge trancheAge,
  }) {
    return _traduire(() async {
      final identifiants = await _auth.signInWithEmailAndPassword(email: email.trim(), password: motDePasse);
      final utilisateur = identifiants.user!;
      await _creerProfilSiAbsent(
        utilisateur.uid,
        pseudo: utilisateur.displayName ?? 'Cavalier',
        trancheAge: trancheAge,
        consentementParent: false,
      );
    });
  }

  @override
  Future<void> envoyerReinitialisation(String email) {
    return _traduire(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  @override
  Future<void> deconnecter() => _traduire(() => _auth.signOut());
}
