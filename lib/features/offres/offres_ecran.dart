import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../comptes/config.dart';
import '../../data/donnees_locales.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../domain/offre.dart';
import '../../state/providers.dart';
import '../infos/pages_info.dart';
import '../compte/compte_ecran.dart';

enum Periode { mensuel, annuel }

/// Prix affichés ; le montant facturé est celui configuré dans Stripe.
const _prix = {
  NiveauOffre.medium: {Periode.mensuel: '1,99 € / mois', Periode.annuel: '19,90 € / an'},
  NiveauOffre.premium: {Periode.mensuel: '3,99 € / mois', Periode.annuel: '39,90 € / an'},
};

/// Les trois offres. Changer d'offre passe toujours par un paiement Stripe :
/// le niveau n'est mis à jour qu'à réception de la confirmation de Stripe.
class OffresEcran extends ConsumerStatefulWidget {
  const OffresEcran({super.key});

  @override
  ConsumerState<OffresEcran> createState() => _OffresEcranState();
}

class _OffresEcranState extends ConsumerState<OffresEcran> {
  Periode _periode = Periode.annuel;
  NiveauOffre? _enCours;

  static String _detail(NiveauOffre n) {
    final quiz = n.quizParGalopParMois == null
        ? 'Quiz illimités'
        : n.quizParGalopParMois == 1
            ? '1 quiz par Galop et par mois'
            : '${n.quizParGalopParMois} quiz par Galop et par mois';
    final fiches = n.fichesParGalop == null ? 'toutes les fiches' : '${n.fichesParGalop} fiches par Galop';
    final extra = switch (n) {
      NiveauOffre.premium => ' · examen blanc · révision du jour',
      NiveauOffre.medium => ' · examen blanc',
      _ => '',
    };
    return '$quiz · $fiches$extra';
  }

  Future<void> _choisir(NiveauOffre niveau) async {
    final compte = ref.read(compteProvider).valueOrNull;
    if (compte == null) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CompteEcran()));
      return;
    }
    setState(() => _enCours = niveau);
    try {
      final jeton = await ref.read(serviceCompteProvider).jeton();
      final url = await ref.read(apiAbonnementProvider).paiement(
            jeton: jeton,
            niveau: niveau.name,
            periode: _periode.name,
          );
      await launchUrl(url, webOnlyWindowName: '_self');
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actuel = ref.watch(offreProvider);
    final comptesActifs = ref.watch(serviceCompteProvider).disponible;
    final moinsDe15 = ref.watch(trancheAgeProvider) == TrancheAge.moinsDe15;
    final textes = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Les offres')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (ref.watch(profilProvider).valueOrNull?.vie == true) ...[
              Text(
                'Tu as le Premium à vie : tout est inclus, il n’y a rien à payer.',
                style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
            ],
            if (ref.watch(profilProvider).valueOrNull case final p? when p.planImpaye && !p.vie) ...[
              Text(
                'Ton dernier paiement a été refusé. Règle ta facture depuis « Mon compte » pour retrouver ton offre.',
                style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: context.teintes.faux),
              ),
              const SizedBox(height: 12),
            ],
            if (moinsDe15) ...[
              Text(
                'Tu as moins de 15 ans : demande à un parent avant tout abonnement.',
                style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
            ],
            SegmentedButton<Periode>(
              segments: const [
                ButtonSegment(value: Periode.mensuel, label: Text('Mensuel')),
                ButtonSegment(value: Periode.annuel, label: Text('Annuel')),
              ],
              selected: {_periode},
              onSelectionChanged: (choix) => setState(() => _periode = choix.first),
            ),
            const SizedBox(height: 16),
            for (final niveau in NiveauOffre.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: niveau == NiveauOffre.premium ? context.teintes.carte : context.teintes.surface,
                    border: Border.all(color: niveau == actuel ? Palette.or : context.teintes.trait, width: niveau == actuel ? 2 : 1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(niveau.libelle, style: textes.titleLarge)),
                          Text(
                            niveau == NiveauOffre.gratuit ? '0 €' : _prix[niveau]![_periode]!,
                            style: textes.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(_detail(niveau), style: textes.bodyMedium),
                      const SizedBox(height: 12),
                      if (niveau == actuel)
                        Text('Ton offre actuelle', style: TextStyle(fontWeight: FontWeight.w700, color: context.teintes.accent))
                      else if (niveau != NiveauOffre.gratuit && paiementWebDisponible && comptesActifs)
                        FilledButton(
                          onPressed: _enCours == null ? () => _choisir(niveau) : null,
                          child: Text(_enCours == niveau ? 'Ouverture du paiement…' : 'Choisir ${niveau.libelle}'),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (!comptesActifs)
              Text('Les abonnements ne sont pas encore ouverts sur cette version.', style: textes.bodySmall)
            else if (!paiementWebDisponible)
              Text(
                'Sur téléphone, les abonnements arriveront avec les achats intégrés de l’App Store et de Google Play. '
                'Un abonnement déjà pris avec ton compte s’applique ici dès la connexion.',
                style: textes.bodySmall,
              )
            else
              Text(
                'Paiement sécurisé par Stripe. Résiliable à tout moment depuis « Mon compte ». '
                'Ton offre change dès que Stripe confirme le paiement.',
                style: textes.bodySmall,
              ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 16,
              children: [
                LienInfo('conditions-de-vente.html', 'Conditions de vente'),
                LienInfo('confidentialite.html', 'Confidentialité'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
