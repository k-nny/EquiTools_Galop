import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/donnees_locales.dart';
import '../../design/theme.dart';
import '../../state/providers.dart';

/// Premier lancement : présentation et écran d'âge neutre (tranche, pas de
/// date de naissance). La tranche sert aux règles pour les moins de 15 ans.
class BienvenueEcran extends ConsumerWidget {
  const BienvenueEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;

    void choisir(TrancheAge tranche) => ref.read(trancheAgeProvider.notifier).choisir(tranche);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: [
            Center(
              child: Image.asset(
                'assets/images/logo.png',
                width: 140,
                height: 140,
                semanticLabel: 'Logo EquiTools Galop',
              ),
            ),
            const SizedBox(height: 16),
            Text('EquiTools Galop', textAlign: TextAlign.center, style: textes.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Révise la théorie de tes Galops, du 1 au 7, quelques minutes par jour.',
              textAlign: TextAlign.center,
              style: textes.bodyLarge,
            ),
            const SizedBox(height: 32),
            Text('Quel âge as-tu ?', style: textes.titleLarge),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => choisir(TrancheAge.moinsDe15),
              child: const Text('Moins de 15 ans'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => choisir(TrancheAge.quinzeEtPlus),
              child: const Text('15 ans ou plus'),
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.teintes.carte,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Ta progression reste sur cet appareil. Le compte, facultatif, sert seulement à ton abonnement. Il n’y a pas de publicité.\n\n'
                'EquiTools Galop est une application indépendante, non affiliée à la Fédération française d’équitation. '
                'Elle prépare la théorie ; les Galops se valident au club.',
                style: textes.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
