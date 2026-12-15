import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/theme.dart';
import '../../domain/recherche.dart';
import '../../state/providers.dart';
import '../fiches/fiches_ecran.dart';
import '../lexique/lexique_ecran.dart';

/// Recherche dans les fiches des sept Galops et dans le lexique.
class RechercheEcran extends ConsumerStatefulWidget {
  const RechercheEcran({super.key});

  @override
  ConsumerState<RechercheEcran> createState() => _RechercheEcranState();
}

class _RechercheEcranState extends ConsumerState<RechercheEcran> {
  final _saisie = TextEditingController();
  String _requete = '';

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final offre = ref.watch(offreProvider);
    final fiches = ref.watch(toutesLesFichesProvider);
    final lexique = ref.watch(lexiqueProvider).valueOrNull ?? const [];
    final resultats = fiches.valueOrNull == null ? const <ResultatFiche>[] : rechercherFiches(_requete, fiches.value!);
    final mots = rechercherLexique(_requete, lexique).take(5).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Rechercher')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            TextField(
              controller: _saisie,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Un mot : grasset, fourbure, appuyer…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _requete.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _saisie.clear();
                          _requete = '';
                        }),
                      ),
              ),
              onChanged: (v) => setState(() => _requete = v),
            ),
            const SizedBox(height: 16),
            if (normaliser(_requete).length < 2)
              Text(
                'Cherche dans les fiches des sept Galops et dans le lexique. '
                'Les fiches marquées d’un cadenas s’ouvrent avec une offre supérieure.',
                style: textes.bodyMedium,
              )
            else ...[
              if (mots.isNotEmpty) ...[
                Text('Lexique', style: textes.titleMedium),
                for (final m in mots)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.menu_book_outlined, color: context.teintes.accent),
                    title: Text(m.mot),
                    subtitle: Text(m.definition, maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => afficherMot(context, ref, m),
                  ),
                const Divider(),
              ],
              Text(
                resultats.isEmpty
                    ? 'Aucune fiche ne contient « ${_requete.trim()} ».'
                    : '${resultats.length} fiche${resultats.length > 1 ? 's' : ''}',
                style: textes.titleMedium,
              ),
              for (final r in resultats.take(40))
                TuileFiche(
                  fiche: r.fiche,
                  offre: offre,
                  sousTitre: [
                    'Galop ${r.fiche.galopId.split('-').last} · ${r.fiche.domaine.libelle}',
                    if (r.extrait.isNotEmpty) r.extrait,
                  ].join('\n'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
