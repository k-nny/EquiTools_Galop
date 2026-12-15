import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/donnees_locales.dart';
import '../../state/providers.dart';

/// Réglages d'affichage : thème (système, clair, sombre) et taille du texte.
class ReglagesEcran extends ConsumerWidget {
  const ReglagesEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reglages = ref.watch(reglagesProvider);
    final notifier = ref.read(reglagesProvider.notifier);
    final textes = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Affichage')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('Thème', style: textes.titleLarge),
            const SizedBox(height: 12),
            SegmentedButton<ThemeChoisi>(
              segments: const [
                ButtonSegment(value: ThemeChoisi.systeme, icon: Icon(Icons.brightness_auto), label: Text('Auto')),
                ButtonSegment(value: ThemeChoisi.clair, icon: Icon(Icons.light_mode_outlined), label: Text('Clair')),
                ButtonSegment(value: ThemeChoisi.sombre, icon: Icon(Icons.dark_mode_outlined), label: Text('Sombre')),
              ],
              selected: {reglages.theme},
              onSelectionChanged: (choix) => notifier.choisirTheme(choix.first),
            ),
            const SizedBox(height: 6),
            Text('« Auto » suit le réglage de ton téléphone.', style: textes.bodySmall),
            const SizedBox(height: 28),
            Text('Taille du texte', style: textes.titleLarge),
            Row(
              children: [
                const Text('A', style: TextStyle(fontSize: 14)),
                Expanded(
                  child: Slider(
                    value: reglages.tailleTexte,
                    min: 0.9,
                    max: 1.4,
                    divisions: 5,
                    label: '${(reglages.tailleTexte * 100).round()} %',
                    onChanged: notifier.choisirTaille,
                  ),
                ),
                const Text('A', style: TextStyle(fontSize: 24)),
              ],
            ),
            Text(
              'Les fiches et les questions s’affichent à cette taille. '
              'Exemple : le cheval se monte à gauche, rênes dans la main gauche.',
              style: textes.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
