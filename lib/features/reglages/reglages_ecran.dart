import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/donnees_locales.dart';
import '../../services/rappel.dart';
import '../../state/providers.dart';
import 'sauvegarde_ecran.dart';

/// Réglages d'affichage : thème (système, clair, sombre) et taille du texte.
class ReglagesEcran extends ConsumerWidget {
  const ReglagesEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reglages = ref.watch(reglagesProvider);
    final notifier = ref.read(reglagesProvider.notifier);
    final textes = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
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
            const SizedBox(height: 28),
            Text('Rappel de révision', style: textes.titleLarge),
            const SizedBox(height: 4),
            const _Rappel(),
            const SizedBox(height: 28),
            Text('Changer d’appareil', style: textes.titleLarge),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sync_alt),
              title: const Text('Sauvegarder ou importer ma progression'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SauvegardeEcran())),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rappel extends ConsumerWidget {
  const _Rappel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suivi = ref.watch(suiviProvider);
    final textes = Theme.of(context).textTheme;
    if (!ServiceRappel.disponible) {
      return Text(
        'Le rappel quotidien est disponible dans l’application Android et iPhone. '
        'Sur le web, ta série reste visible sur l’accueil.',
        style: textes.bodyMedium,
      );
    }

    Future<void> activer(int heure) async {
      final ok = await ServiceRappel.instance.activer(heure);
      ref.read(suiviProvider.notifier).reglerRappel(actif: ok, heure: heure);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Les notifications sont refusées. Tu peux les autoriser dans les réglages du téléphone.'),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Me rappeler de réviser chaque jour'),
          subtitle: Text(suivi.rappelActif ? 'Chaque jour à ${suivi.rappelHeure} h' : 'Désactivé'),
          value: suivi.rappelActif,
          onChanged: (oui) async {
            if (oui) {
              await activer(suivi.rappelHeure);
            } else {
              await ServiceRappel.instance.desactiver();
              ref.read(suiviProvider.notifier).reglerRappel(actif: false);
            }
          },
        ),
        if (suivi.rappelActif)
          Row(
            children: [
              const Text('Heure : '),
              DropdownButton<int>(
                value: suivi.rappelHeure.clamp(7, 21).toInt(),
                items: [for (var h = 7; h <= 21; h++) DropdownMenuItem(value: h, child: Text('$h h'))],
                onChanged: (h) => h == null ? null : activer(h),
              ),
            ],
          ),
      ],
    );
  }
}
