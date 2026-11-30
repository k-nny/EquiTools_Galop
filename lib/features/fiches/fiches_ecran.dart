import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/palette.dart';
import '../../domain/contenu_galop.dart';
import '../../domain/fiche.dart';
import '../../domain/offre.dart';
import '../../domain/quota.dart';
import '../../state/providers.dart';

class FichesEcran extends ConsumerWidget {
  const FichesEcran({super.key, required this.contenu});

  final ContenuGalop contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offre = ref.watch(offreProvider);
    final fiches = contenu.fichesVisibles(inclureBrouillons: inclureBrouillons);

    return Scaffold(
      appBar: AppBar(title: Text('Fiches · ${contenu.galop.libelle}')),
      body: fiches.isEmpty
          ? const Center(child: Text('Pas encore de fiche pour ce Galop.'))
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: fiches.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 20, endIndent: 20),
              itemBuilder: (context, i) {
                final fiche = fiches[i];
                final accessible = Quota.ficheAccessible(offre, fiche);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  title: Text(fiche.titre, style: Theme.of(context).textTheme.titleMedium),
                  subtitle: Text(fiche.domaine.libelle),
                  trailing: accessible
                      ? const Icon(Icons.chevron_right)
                      : const Icon(Icons.lock_outline, color: Palette.orFonce),
                  onTap: () {
                    if (accessible) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => FicheEcran(fiche: fiche)),
                      );
                    } else {
                      final niveau = NiveauOffre.niveauPourFiche(fiche.rang);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Cette fiche est disponible à partir du niveau ${niveau.libelle}.')),
                      );
                    }
                  },
                );
              },
            ),
    );
  }
}

class FicheEcran extends StatelessWidget {
  const FicheEcran({super.key, required this.fiche});

  final Fiche fiche;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    // Un intertitre peut être collé au paragraphe qui le suit : on le sépare.
    final blocs = fiche.contenu
        .split(RegExp(r'\n\s*\n'))
        .expand((b) => b.startsWith('## ') && b.contains('\n')
            ? [b.substring(0, b.indexOf('\n')), b.substring(b.indexOf('\n') + 1)]
            : [b])
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(fiche.titre)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              fiche.domaine.libelle.toUpperCase(),
              style: textes.labelMedium?.copyWith(color: Palette.orFonce, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final bloc in blocs) ...[
              _Bloc(texte: bloc.trim()),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

/// Un intertitre (« ## »), un paragraphe, ou une liste si toutes ses lignes
/// commencent par « - ».
class _Bloc extends StatelessWidget {
  const _Bloc({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    if (texte.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(texte.substring(3).trim(), style: Theme.of(context).textTheme.titleLarge),
      );
    }
    final lignes = texte.split('\n');
    final estListe = lignes.every((l) => l.trimLeft().startsWith('- '));
    if (!estListe) return Text(texte, style: style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final ligne in lignes)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: style?.copyWith(color: Palette.or)),
                Expanded(child: Text(ligne.trimLeft().substring(2), style: style)),
              ],
            ),
          ),
      ],
    );
  }
}
