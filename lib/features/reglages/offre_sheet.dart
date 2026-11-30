import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Lot 1 : simulation du niveau d'offre pour tester les quotas.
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
