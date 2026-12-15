import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/palette.dart';
import '../design/theme.dart';
import '../domain/contenu_galop.dart';
import '../domain/galop.dart';
import '../domain/statut_contenu.dart';
import '../state/providers.dart';
import 'service_admin.dart';

/// Choix du Galop en haut des onglets de contenu.
class _ChoixGalop extends StatelessWidget {
  const _ChoixGalop({required this.galop, required this.onChange});

  final Galop galop;
  final ValueChanged<Galop> onChange;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final g in Galop.cavalier)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text('G${g.niveau}'),
                  selected: g.niveau == galop.niveau,
                  onSelected: (_) => onChange(g),
                ),
              ),
          ],
        ),
      );
}

String _texteContenu(ContenuGalop? contenu, String id) {
  if (contenu == null) return id;
  for (final q in contenu.questions) {
    if (q.id == id) return q.enonce;
  }
  for (final f in contenu.fiches) {
    if (f.id == id) return 'Fiche : ${f.titre}';
  }
  return id;
}

// ---------------------------------------------------------------------------
// Questions les plus ratées (statistiques anonymes)
// ---------------------------------------------------------------------------

class OngletQuestionsRatees extends ConsumerStatefulWidget {
  const OngletQuestionsRatees({super.key});

  @override
  ConsumerState<OngletQuestionsRatees> createState() => _OngletQuestionsRateesState();
}

class _OngletQuestionsRateesState extends ConsumerState<OngletQuestionsRatees> {
  Galop _galop = const Galop(1);
  List<Map<String, dynamic>>? _questions;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _questions = null);
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'statsQuestions', 'galopId': _galop.id});
      if (!mounted) return;
      setState(() {
        _questions = [for (final e in (d['questions'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
        _erreur = null;
      });
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() {
        _questions = const [];
        _erreur = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final contenu = ref.watch(contenuBrutProvider(_galop)).valueOrNull;
    final questions = _questions;
    final textes = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ChoixGalop(
            galop: _galop,
            onChange: (g) {
              _galop = g;
              _charger();
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Taux d’échec des questions vues au moins 5 fois (réponses anonymes). '
            'Une question très ratée est peut-être mal formulée ou a un piège trop dur.',
            style: textes.bodySmall,
          ),
          if (_erreur != null) Text(_erreur!, style: const TextStyle(color: Palette.faux)),
          if (questions == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (questions.isEmpty && _erreur == null)
            const Padding(padding: EdgeInsets.only(top: 12), child: Text('Pas encore assez de réponses pour ce Galop.'))
          else
            for (final q in questions.take(60))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: (q['taux'] as num) >= 60 ? Palette.faux : context.teintes.carte,
                  foregroundColor: (q['taux'] as num) >= 60 ? Colors.white : null,
                  child: Text('${q['taux']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                title: Text(_texteContenu(contenu, '${q['id']}'), maxLines: 3, overflow: TextOverflow.ellipsis),
                subtitle: Text('${q['ratees']} ratées sur ${q['vues']} · ${q['id']}'),
              ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Relecture : statuts des questions et des fiches, publiés en ligne
// ---------------------------------------------------------------------------

class OngletRelecture extends ConsumerStatefulWidget {
  const OngletRelecture({super.key});

  @override
  ConsumerState<OngletRelecture> createState() => _OngletRelectureState();
}

class _OngletRelectureState extends ConsumerState<OngletRelecture> {
  Galop _galop = const Galop(1);
  StatutContenu? _filtre = StatutContenu.relue;
  Map<String, StatutContenu>? _enLigne;
  String? _erreur;
  String? _info;
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _enLigne = null);
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'statutsLister', 'galopId': _galop.id});
      final brut = Map<String, dynamic>.from(d['statuts'] as Map? ?? const {});
      final statuts = <String, StatutContenu>{};
      for (final e in brut.entries) {
        try {
          statuts[e.key] = StatutContenu.depuisCode('${e.value}');
        } on FormatException {
          // statut inconnu : ignoré
        }
      }
      if (mounted) setState(() {
        _enLigne = statuts;
        _erreur = null;
      });
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() {
        _enLigne = const {};
        _erreur = e.message;
      });
    }
  }

  Future<void> _definir(Map<String, StatutContenu> changements) async {
    if (changements.isEmpty) return;
    setState(() {
      _envoi = true;
      _erreur = null;
      _info = null;
    });
    try {
      await ref.read(serviceAdminProvider).appeler({
        'action': 'statutsDefinir',
        'galopId': _galop.id,
        'statuts': {for (final e in changements.entries) e.key: e.value.code},
      });
      if (!mounted) return;
      setState(() {
        _enLigne = {...?_enLigne, ...changements};
        _info = changements.length == 1 ? 'Statut enregistré.' : '${changements.length} contenus mis à jour.';
      });
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contenu = ref.watch(contenuBrutProvider(_galop)).valueOrNull;
    final enLigne = _enLigne;
    final textes = Theme.of(context).textTheme;
    if (contenu == null || enLigne == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // Statut effectif : celui enregistré en ligne, sinon celui du fichier.
    final elements = <(String, String, StatutContenu)>[
      for (final f in contenu.fiches) (f.id, 'Fiche : ${f.titre}', enLigne[f.id] ?? f.statut),
      for (final q in contenu.questions) (q.id, q.enonce, enLigne[q.id] ?? q.statut),
    ];
    int nombre(StatutContenu s) => elements.where((e) => e.$3 == s).length;
    final visibles = [for (final e in elements) if (_filtre == null || e.$3 == _filtre) e];
    final relues = {for (final e in elements) if (e.$3 == StatutContenu.relue) e.$1: StatutContenu.publiee};

    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ChoixGalop(
            galop: _galop,
            onChange: (g) {
              _galop = g;
              _charger();
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(label: Text('Tout (${elements.length})'), selected: _filtre == null, onSelected: (_) => setState(() => _filtre = null)),
              for (final s in StatutContenu.values)
                ChoiceChip(
                  label: Text('${_libelle(s)} (${nombre(s)})'),
                  selected: _filtre == s,
                  onSelected: (_) => setState(() => _filtre = s),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Un changement de statut est appliqué dans l’app de tous les utilisateurs '
            'sans nouvelle version. Seul le contenu « publié » est visible.',
            style: textes.bodySmall,
          ),
          if (relues.isNotEmpty) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _envoi
                  ? null
                  : () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          title: const Text('Publier le contenu relu'),
                          content: Text('${relues.length} contenus relus du ${_galop.libelle} deviendront visibles pour tous.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Annuler')),
                            FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Publier')),
                          ],
                        ),
                      );
                      if (ok == true) await _definir(relues);
                    },
              icon: const Icon(Icons.publish),
              label: Text('Publier les ${relues.length} contenus relus'),
            ),
          ],
          if (_erreur != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_erreur!, style: const TextStyle(color: Palette.faux))),
          if (_info != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_info!, style: TextStyle(color: context.teintes.accent))),
          const SizedBox(height: 8),
          for (final (id, texte, statut) in visibles.take(200))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(texte, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('$id · ${_libelle(statut)}${enLigne.containsKey(id) ? ' (en ligne)' : ''}'),
              trailing: PopupMenuButton<StatutContenu>(
                enabled: !_envoi,
                tooltip: 'Changer le statut',
                onSelected: (s) => _definir({id: s}),
                itemBuilder: (_) => [
                  for (final s in StatutContenu.values)
                    if (s != statut) PopupMenuItem(value: s, child: Text('Passer en « ${_libelle(s)} »')),
                ],
              ),
              onTap: () => _detail(context, id, texte, contenu),
            ),
          if (visibles.length > 200) Text('… et ${visibles.length - 200} autres.', style: textes.bodySmall),
        ],
      ),
    );
  }

  void _detail(BuildContext context, String id, String texte, ContenuGalop contenu) {
    final question = contenu.questions.where((q) => q.id == id).firstOrNull;
    final fiche = contenu.fiches.where((f) => f.id == id).firstOrNull;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, controleur) => ListView(
          controller: controleur,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text(texte, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (question != null) ...[
              for (final (i, c) in question.choix.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${i == 0 && question.choix.length > 1 ? '✓' : '·'} $c'),
                ),
              if (question.explication.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(question.explication, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
            if (fiche != null) Text(fiche.contenu),
          ],
        ),
      ),
    );
  }

  static String _libelle(StatutContenu s) => switch (s) {
        StatutContenu.brouillon => 'brouillon',
        StatutContenu.relue => 'relu',
        StatutContenu.publiee => 'publié',
        StatutContenu.retiree => 'retiré',
      };
}
