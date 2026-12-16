import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../comptes/profil_compte.dart';
import '../../state/providers.dart';

/// Retour depuis Stripe (?paiement=ok ou ?paiement=annule) : un message.
/// L'offre s'actualise seule quand le webhook Stripe met le profil à jour
/// (il est lu en direct dans Firestore). Par sécurité, au retour d'un
/// paiement, l'app demande aussi au serveur de relire l'abonnement dans
/// Stripe : l'offre s'active même si le webhook n'est pas arrivé.
class Retours extends ConsumerStatefulWidget {
  const Retours({super.key, required this.child, required this.messager});

  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messager;

  @override
  ConsumerState<Retours> createState() => _RetoursState();
}

class _RetoursState extends ConsumerState<Retours> {
  @override
  void initState() {
    super.initState();
    final retour = Uri.base.queryParameters['paiement'];
    final message = switch (retour) {
      'ok' => 'Paiement reçu : ton offre s’active dans quelques secondes.',
      'annule' => 'Paiement annulé : rien n’a été débité.',
      _ => null,
    };
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.messager.currentState?.showSnackBar(SnackBar(content: Text(message)));
      });
    }
    if (retour == 'ok') _synchroniser();
  }

  /// Quelques essais espacés : au retour sur le site, la session Firebase
  /// met un instant à se rétablir.
  Future<void> _synchroniser() async {
    for (final attente in const [3, 6, 12]) {
      await Future<void>.delayed(Duration(seconds: attente));
      if (!mounted) return;
      try {
        final jeton = await ref.read(serviceCompteProvider).jeton();
        await ref.read(apiAbonnementProvider).synchroniser(jeton: jeton);
        return;
      } on ErreurCompte catch (e) {
        // Offre non reconnue : inutile de réessayer, on prévient.
        if (e.message.contains('pas reconnue')) {
          widget.messager.currentState?.showSnackBar(SnackBar(content: Text(e.message)));
          return;
        }
      } catch (_) {
        // Session pas encore prête ou réseau : on réessaie.
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
