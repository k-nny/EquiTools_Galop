import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/depot_local.dart';
import '../../state/providers.dart';

/// Exporter ou importer sa progression (quiz, fiches lues, série, cartes…),
/// pour changer de téléphone sans compte. La sauvegarde est un texte que
/// l'on copie, puis colle sur l'autre appareil : rien ne passe par nos
/// serveurs.
class SauvegardeEcran extends ConsumerStatefulWidget {
  const SauvegardeEcran({super.key});

  @override
  ConsumerState<SauvegardeEcran> createState() => _SauvegardeEcranState();
}

class _SauvegardeEcranState extends ConsumerState<SauvegardeEcran> {
  final _texte = TextEditingController();
  String? _erreur;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _copier() async {
    final export = ref.read(depotLocalProvider).exporter(ref.read(horlogeProvider)());
    await Clipboard.setData(ClipboardData(text: export));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Sauvegarde copiée. Colle-la sur ton autre appareil (par exemple dans un message à toi-même).'),
    ));
  }

  Future<void> _coller() async {
    final presse = await Clipboard.getData(Clipboard.kTextPlain);
    if (presse?.text != null) setState(() => _texte.text = presse!.text!);
  }

  Future<void> _importer() async {
    final donnees = () {
      try {
        return DepotLocal.lireExport(_texte.text);
      } on FormatException catch (e) {
        setState(() => _erreur = e.message);
        return null;
      }
    }();
    if (donnees == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Remplacer ta progression ?'),
        content: Text(
          'La sauvegarde contient ${donnees.quiz.length} quiz terminés et ${donnees.fichesLues.length} fiches lues. '
          'Elle remplacera la progression enregistrée sur cet appareil.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Remplacer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    ref.read(depotLocalProvider).remplacer(donnees);
    // Tous les états lus depuis les données locales sont relus.
    ref
      ..invalidate(historiqueProvider)
      ..invalidate(suiviProvider)
      ..invalidate(galopViseProvider)
      ..invalidate(trancheAgeProvider)
      ..invalidate(reglagesProvider);
    setState(() {
      _erreur = null;
      _texte.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Progression importée.')));
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final d = ref.read(depotLocalProvider).donnees;
    return Scaffold(
      appBar: AppBar(title: const Text('Sauvegarder ma progression')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Ta progression (quiz, fiches lues, favoris, série, cartes, records) est enregistrée sur cet appareil. '
              'Pour la retrouver sur un autre, copie la sauvegarde ici, puis colle-la là-bas. '
              'Les abonnements, eux, suivent ton compte.',
              style: textes.bodyMedium,
            ),
            const SizedBox(height: 20),
            Text('Exporter', style: textes.titleLarge),
            const SizedBox(height: 6),
            Text('${d.quiz.length} quiz terminés, ${d.fichesLues.length} fiches lues.', style: textes.bodySmall),
            const SizedBox(height: 8),
            FilledButton.icon(onPressed: _copier, icon: const Icon(Icons.copy), label: const Text('Copier ma sauvegarde')),
            const SizedBox(height: 28),
            Text('Importer', style: textes.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _texte,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                labelText: 'Sauvegarde à importer',
                errorText: _erreur,
                suffixIcon: IconButton(tooltip: 'Coller', icon: const Icon(Icons.paste), onPressed: _coller),
              ),
              onChanged: (_) => setState(() => _erreur = null),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _texte.text.trim().isEmpty ? null : _importer,
              icon: const Icon(Icons.download),
              label: const Text('Importer cette sauvegarde'),
            ),
          ],
        ),
      ),
    );
  }
}
