import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/donnees_locales.dart';
import '../../design/palette.dart';
import '../../domain/offre.dart';
import '../../state/providers.dart';

Future<void> afficherOffreSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Palette.ivoire,
    showDragHandle: true,
    builder: (_) => const _OffreSheet(),
  );
}

/// Simulation du niveau d'offre pour tester les quotas.
/// Les vrais achats arrivent avec RevenueCat.
class _OffreSheet extends ConsumerWidget {
  const _OffreSheet();

  static String _detail(NiveauOffre n) {
    final quiz = n.quizParGalopParMois == null
        ? 'quiz illimités'
        : '${n.quizParGalopParMois} quiz par Galop et par mois';
    final fiches = n.fichesParGalop == null ? 'toutes les fiches' : '${n.fichesParGalop} fiches par Galop';
    return '$quiz · $fiches';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actuel = ref.watch(offreProvider);
    final moinsDe15 = ref.watch(trancheAgeProvider) == TrancheAge.moinsDe15;
    final textes = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Niveau d’offre (simulation)', style: textes.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Le paiement arrive dans un prochain lot. Ce choix sert à tester les quotas.',
              style: textes.bodySmall,
            ),
            if (moinsDe15) ...[
              const SizedBox(height: 8),
              Text(
                'Tu as moins de 15 ans : demande à un parent avant tout abonnement.',
                style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 12),
            for (final niveau in NiveauOffre.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  niveau == actuel ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: niveau == actuel ? Palette.or : Palette.charbon,
                ),
                title: Text(niveau.libelle, style: textes.titleMedium),
                subtitle: Text(_detail(niveau)),
                onTap: () {
                  ref.read(offreProvider.notifier).simuler(niveau);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}
