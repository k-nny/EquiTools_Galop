import 'package:flutter/material.dart';

/// Retour depuis Stripe (?paiement=ok ou ?paiement=annule) : un message.
/// L'offre elle-même s'actualise seule, car le profil est lu en direct dans
/// Firestore dès que le webhook Stripe l'a mis à jour.
class Retours extends StatefulWidget {
  const Retours({super.key, required this.child, required this.messager});

  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messager;

  @override
  State<Retours> createState() => _RetoursState();
}

class _RetoursState extends State<Retours> {
  @override
  void initState() {
    super.initState();
    final message = switch (Uri.base.queryParameters['paiement']) {
      'ok' => 'Paiement reçu : ton offre s’active dans quelques secondes.',
      'annule' => 'Paiement annulé : rien n’a été débité.',
      _ => null,
    };
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.messager.currentState?.showSnackBar(SnackBar(content: Text(message)));
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
