import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/theme.dart';
import '../../domain/lexique.dart';
import '../../domain/recherche.dart';
import '../../state/providers.dart';
import '../fiches/fiches_ecran.dart';

/// Le vocabulaire équestre, du Galop 1 au Galop 7, consultable hors ligne.
class LexiqueEcran extends ConsumerStatefulWidget {
  const LexiqueEcran({super.key});

  @override
  ConsumerState<LexiqueEcran> createState() => _LexiqueEcranState();
}

class _LexiqueEcranState extends ConsumerState<LexiqueEcran> {
  String _requete = '';

  /// `null` : tous les Galops.
  int? _galop;

  @override
  Widget build(BuildContext context) {
    final lexique = ref.watch(lexiqueProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Lexique')),
      body: SafeArea(
        child: lexique.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Lexique illisible : $e')),
          data: (tous) {
            final filtres = [
              for (final m in (normaliser(_requete).length >= 2 ? rechercherLexique(_requete, tous) : tous))
                if (_galop == null || m.galop <= _galop!) m,
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                TextField(
                  decoration: const InputDecoration(hintText: 'Chercher un mot', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => setState(() => _requete = v),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(label: const Text('Tous'), selected: _galop == null, onSelected: (_) => setState(() => _galop = null)),
                      for (var n = 1; n <= 7; n++)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text('Jusqu’au G$n'),
                            selected: _galop == n,
                            onSelected: (_) => setState(() => _galop = n),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text('${filtres.length} mot${filtres.length > 1 ? 's' : ''}', style: Theme.of(context).textTheme.bodySmall),
                for (final m in filtres)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.mot, style: Theme.of(context).textTheme.titleMedium),
                    subtitle: Text(m.definition),
                    trailing: Text('G${m.galop}', style: TextStyle(color: context.teintes.accent, fontWeight: FontWeight.w700)),
                    onTap: () => afficherMot(context, ref, m),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Fenêtre d'un mot : définition, et la fiche qui le développe.
void afficherMot(BuildContext context, WidgetRef ref, MotLexique mot) {
  final fiche = mot.fiche == null ? null : ref.read(ficheParIdProvider(mot.fiche!));
  showDialog<void>(
    context: context,
    builder: (dialogue) => AlertDialog(
      title: Text(mot.mot),
      content: Text('${mot.definition}\n\nGalop ${mot.galop}.'),
      actions: [
        if (fiche != null)
          TextButton(
            onPressed: () {
              Navigator.of(dialogue).pop();
              ouvrirFiche(context, ref, fiche);
            },
            child: const Text('Voir la fiche'),
          ),
        TextButton(onPressed: () => Navigator.of(dialogue).pop(), child: const Text('Fermer')),
      ],
    ),
  );
}
