import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/theme.dart';
import '../../domain/cartes.dart';
import '../../state/providers.dart';
import '../../widgets/schema_image.dart';
import '../fiches/fiches_ecran.dart';

/// Paquets de cartes : le lexique et les parties (cheval, pied, selle, filet).
enum Paquet {
  lexique('Lexique', 'Un mot au recto, sa définition au verso.', Icons.translate),
  parties('Parties du cheval et matériel', 'Un repère sur un schéma : retrouve son nom.', Icons.pets);

  const Paquet(this.titre, this.description, this.icone);
  final String titre;
  final String description;
  final IconData icone;
}

final cartesPartiesProvider = FutureProvider<List<Carte>>((ref) async {
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/contenu/cartes_parties.json')) as Map<String, dynamic>;
    return [
      for (final c in (json['cartes'] as List).cast<Map<String, dynamic>>())
        Carte(
          id: c['id'] as String,
          recto: c['recto'] as String,
          verso: '${c['verso']}\n\n${c['explication']}',
          galop: c['galop'] as int,
          schema: c['schema'] as String,
          repere: (x: ((c['repere'] as List)[0] as num).toDouble(), y: ((c['repere'] as List)[1] as num).toDouble()),
          ficheId: c['fiche'] as String?,
        ),
    ];
  } catch (_) {
    return const [];
  }
});

final cartesLexiqueProvider = FutureProvider<List<Carte>>((ref) async {
  final mots = await ref.watch(lexiqueProvider.future);
  return [
    for (final m in mots)
      Carte(id: 'lex:${m.mot}', recto: m.mot, verso: m.definition, galop: m.galop, ficheId: m.fiche),
  ];
});

/// Cartes du paquet jusqu'au Galop visé (les notions des Galops précédents
/// restent au programme).
final cartesDuPaquetProvider = Provider.family<AsyncValue<List<Carte>>, Paquet>((ref, paquet) {
  final galop = ref.watch(galopViseProvider).niveau;
  final source = paquet == Paquet.lexique ? ref.watch(cartesLexiqueProvider) : ref.watch(cartesPartiesProvider);
  return source.whenData((cartes) => [for (final c in cartes) if (c.galop <= galop) c]);
});

class CartesEcran extends ConsumerWidget {
  const CartesEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;
    final etats = ref.watch(suiviProvider).cartes;
    final maintenant = ref.watch(horlogeProvider)();
    final galop = ref.watch(galopViseProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cartes de révision')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Jusqu’au ${galop.libelle}. Les cartes que tu sais reviennent de plus en plus tard ; '
              'celles que tu rates reviennent le jour même, en premier.',
              style: textes.bodyMedium,
            ),
            const SizedBox(height: 16),
            for (final paquet in Paquet.values)
              ref.watch(cartesDuPaquetProvider(paquet)).when(
                    loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (cartes) {
                      final aRevoir = paquetDuJour(cartes, etats, maintenant).length;
                      final sues = cartesMaitrisees(cartes, etats);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: aRevoir == 0
                              ? null
                              : () => Navigator.of(context).push(MaterialPageRoute<void>(
                                    builder: (_) => SeanceCartesEcran(paquet: paquet, cartes: paquetDuJour(cartes, etats, maintenant)),
                                  )),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(paquet.icone, size: 32, color: context.teintes.accent),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(paquet.titre, style: textes.titleMedium),
                                      Text(paquet.description, style: textes.bodySmall),
                                      const SizedBox(height: 6),
                                      LinearProgressIndicator(value: cartes.isEmpty ? 0 : sues / cartes.length),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$sues/${cartes.length} maîtrisées · '
                                        '${aRevoir == 0 ? 'rien à revoir aujourd’hui' : '$aRevoir à revoir aujourd’hui'}',
                                        style: textes.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (aRevoir > 0) const Icon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }
}

/// Une séance : on retourne chaque carte, puis « Je savais » ou « À revoir ».
/// Une carte ratée revient en fin de séance.
class SeanceCartesEcran extends ConsumerStatefulWidget {
  const SeanceCartesEcran({super.key, required this.paquet, required this.cartes});

  final Paquet paquet;
  final List<Carte> cartes;

  @override
  ConsumerState<SeanceCartesEcran> createState() => _SeanceCartesEcranState();
}

class _SeanceCartesEcranState extends ConsumerState<SeanceCartesEcran> {
  late final List<Carte> _file = [...widget.cartes];
  int _sues = 0;
  int _vues = 0;
  bool _retournee = false;

  void _noter(bool sue) {
    final carte = _file.removeAt(0);
    ref.read(suiviProvider.notifier).noterCarte(carte.id, sue);
    setState(() {
      _vues++;
      if (sue) {
        _sues++;
      } else if (_file.length > 1) {
        // Ratée : elle revient un peu plus loin dans la séance.
        _file.insert(min(3, _file.length), carte);
      } else {
        _file.add(carte);
      }
      _retournee = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.paquet.titre)),
      body: SafeArea(
        child: _file.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Icon(Icons.check_circle, size: 64, color: context.teintes.juste),
                  const SizedBox(height: 12),
                  Text('Séance terminée', style: textes.headlineSmall, textAlign: TextAlign.center),
                  Text('$_vues cartes retournées, $_sues sues du premier coup ou après révision.',
                      style: textes.bodyLarge, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Terminer')),
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${_file.length} carte${_file.length > 1 ? 's' : ''} à revoir', style: textes.labelLarge),
                    const SizedBox(height: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _retournee = !_retournee),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          transitionBuilder: (enfant, animation) => AnimatedBuilder(
                            animation: animation,
                            child: enfant,
                            builder: (_, e) => Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()..rotateY((1 - animation.value) * pi / 2),
                              child: e,
                            ),
                          ),
                          child: _Face(
                            key: ValueKey('${_file.first.id}-$_retournee'),
                            carte: _file.first,
                            verso: _retournee,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (!_retournee)
                      FilledButton.icon(
                        onPressed: () => setState(() => _retournee = true),
                        icon: const Icon(Icons.flip),
                        label: const Text('Retourner la carte'),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _noter(false),
                              icon: Icon(Icons.replay, color: context.teintes.faux),
                              label: const Text('À revoir'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _noter(true),
                              icon: const Icon(Icons.check),
                              label: const Text('Je savais'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Face extends ConsumerWidget {
  const _Face({super.key, required this.carte, required this.verso});

  final Carte carte;
  final bool verso;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;
    final fiche = carte.ficheId == null ? null : ref.watch(ficheParIdProvider(carte.ficheId!));
    return Semantics(
      button: true,
      label: verso ? 'Verso de la carte' : 'Recto de la carte, touche pour retourner',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: verso ? context.teintes.carte : context.teintes.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.teintes.trait),
          boxShadow: const [BoxShadow(blurRadius: 12, color: Color(0x1A000000), offset: Offset(0, 4))],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (carte.schema != null && !verso) ...[
                SchemaImage(schema: carte.schema!, repere: carte.repere, agrandissable: false),
                const SizedBox(height: 12),
              ],
              if (!verso)
                Text(carte.recto,
                    style: carte.schema == null ? textes.headlineMedium : textes.titleMedium, textAlign: TextAlign.center)
              else ...[
                if (carte.schema == null) Text(carte.recto, style: textes.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(carte.verso, style: textes.bodyLarge, textAlign: TextAlign.center),
                if (fiche != null)
                  TextButton.icon(
                    onPressed: () => ouvrirFiche(context, ref, fiche),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text('Fiche « ${fiche.titre} »'),
                  ),
              ],
              if (!verso)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('Touche la carte pour la retourner', style: textes.bodySmall),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
