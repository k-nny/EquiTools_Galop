import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../comptes/profil_compte.dart';
import '../../domain/offre.dart';
import '../../state/providers.dart';

/// Attentes entre deux relectures de l'offre au retour du paiement : la
/// session Firebase met un instant à se rétablir, Stripe à créer l'abonnement.
const attentesRetourPaiement = [
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 8),
  Duration(seconds: 15),
];

/// Garde l'offre à jour sans que l'élève ait à recharger la page.
///
/// Le webhook Stripe met le profil à jour, et l'app le lit en direct. Par
/// sécurité, l'app demande aussi au serveur de relire l'abonnement :
///  - au retour du paiement (?paiement=ok), jusqu'à voir l'offre active ;
///  - au retour du portail (?abonnement=retour) ;
///  - à l'ouverture, si la période payée est passée ou un paiement refusé.
class Retours extends ConsumerStatefulWidget {
  const Retours({super.key, required this.child, required this.messager, this.adresse});

  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messager;

  /// Adresse de la page (pour les tests) ; sinon celle du navigateur.
  final Uri? adresse;

  @override
  ConsumerState<Retours> createState() => _RetoursState();
}

class _RetoursState extends ConsumerState<Retours> {
  /// Une seule vérification par ouverture de l'app et par compte.
  String? _verifie;
  bool _relectureEnCours = false;

  @override
  void initState() {
    super.initState();
    final parametres = (widget.adresse ?? Uri.base).queryParameters;
    switch (parametres['paiement']) {
      case 'ok':
        _annoncer('Paiement reçu : ton offre s’active dans quelques secondes.');
        _attendreOffre();
      case 'annule':
        _annoncer('Paiement annulé : rien n’a été débité.');
    }
    if (parametres['abonnement'] == 'retour') _relireAuRetourDuPortail();
  }

  void _annoncer(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messager = widget.messager.currentState;
      messager?.hideCurrentSnackBar();
      messager?.showSnackBar(SnackBar(content: Text(message)));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Relit l'offre dans Stripe. Renvoie son code (« premium »…), ou `null`
  /// si la session n'est pas prête ou si le serveur ne répond pas.
  Future<String?> _relire() async {
    try {
      final jeton = await ref.read(serviceCompteProvider).jeton();
      return await ref.read(apiAbonnementProvider).synchroniser(jeton: jeton);
    } on ErreurCompte catch (e) {
      // Offre non reconnue : inutile de réessayer, on prévient.
      if (e.message.contains('pas reconnue')) rethrow;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _attendreOffre() async {
    _relectureEnCours = true;
    try {
      for (final attente in attentesRetourPaiement) {
        await Future<void>.delayed(attente);
        if (!mounted) return;
        final code = await _relire();
        if (!mounted) return;
        final offre = NiveauOffre.values.where((n) => n.name == code).firstOrNull;
        if (offre != null && offre != NiveauOffre.gratuit) {
          _annoncer('Ton offre ${offre.libelle} est active.');
          return;
        }
      }
      _annoncer('Stripe n’a pas encore confirmé ton paiement. Dans un instant, ouvre « Mon compte » puis « Actualiser mon offre ».');
    } on ErreurCompte catch (e) {
      if (mounted) _annoncer(e.message);
    } finally {
      _relectureEnCours = false;
    }
  }

  Future<void> _relireAuRetourDuPortail() async {
    for (final attente in attentesRetourPaiement.take(3)) {
      await Future<void>.delayed(attente);
      if (!mounted) return;
      try {
        if (await _relire() != null) return;
      } on ErreurCompte catch (e) {
        if (mounted) _annoncer(e.message);
        return;
      }
    }
  }

  void _verifierSiBesoin(ProfilCompte? profil) {
    if (profil == null || _relectureEnCours || _verifie == profil.id) return;
    if (!profil.offreAVerifier(ref.read(horlogeProvider)())) return;
    _verifie = profil.id;
    _relire().ignore();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profilProvider, (_, profil) => _verifierSiBesoin(profil.valueOrNull));
    return widget.child;
  }
}
