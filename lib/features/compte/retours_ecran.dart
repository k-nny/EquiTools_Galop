import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import 'compte_ecran.dart';

/// Gère les retours vers l'app :
/// - depuis Stripe (?paiement=ok) : relit le profil jusqu'à ce que le webhook
///   ait mis à jour l'offre ;
/// - depuis le lien « mot de passe oublié » : demande le nouveau mot de passe.
class Retours extends ConsumerStatefulWidget {
  const Retours({super.key, required this.child, required this.messager, required this.navigateur});

  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messager;
  final GlobalKey<NavigatorState> navigateur;

  @override
  ConsumerState<Retours> createState() => _RetoursState();
}

class _RetoursState extends ConsumerState<Retours> {
  StreamSubscription<void>? _recuperation;
  Timer? _relecture;

  @override
  void initState() {
    super.initState();
    _recuperation = ref.read(serviceCompteProvider).recuperationMotDePasse.listen((_) {
      widget.navigateur.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => const NouveauMotDePasseEcran()),
      );
    });
    final paiement = Uri.base.queryParameters['paiement'];
    if (paiement == 'ok') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.messager.currentState?.showSnackBar(
          const SnackBar(content: Text('Paiement reçu : ton offre s’active dans quelques secondes.')),
        );
      });
      // Le webhook Stripe arrive en général en quelques secondes.
      var essais = 0;
      _relecture = Timer.periodic(const Duration(seconds: 3), (minuteur) {
        ref.invalidate(profilProvider);
        if (++essais >= 10) minuteur.cancel();
      });
    } else if (paiement == 'annule') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.messager.currentState?.showSnackBar(
          const SnackBar(content: Text('Paiement annulé : rien n’a été débité.')),
        );
      });
    }
  }

  @override
  void dispose() {
    _recuperation?.cancel();
    _relecture?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class NouveauMotDePasseEcran extends ConsumerStatefulWidget {
  const NouveauMotDePasseEcran({super.key});

  @override
  ConsumerState<NouveauMotDePasseEcran> createState() => _NouveauMotDePasseEcranState();
}

class _NouveauMotDePasseEcranState extends ConsumerState<NouveauMotDePasseEcran> {
  final _cle = GlobalKey<FormState>();
  final _motDePasse = TextEditingController();
  bool _enCours = false;

  @override
  void dispose() {
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (!_cle.currentState!.validate()) return;
    setState(() => _enCours = true);
    try {
      await ref.read(serviceCompteProvider).changerMotDePasse(_motDePasse.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe changé.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau mot de passe')),
      body: SafeArea(
        child: Form(
          key: _cle,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _motDePasse,
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                decoration: const InputDecoration(labelText: 'Nouveau mot de passe (8 caractères minimum)'),
                validator: (v) => (v ?? '').length < 8 ? '8 caractères minimum' : null,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _enCours ? null : _valider,
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
