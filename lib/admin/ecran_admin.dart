import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/palette.dart';
import '../design/theme.dart';
import 'diagnostic_paiement.dart';
import 'onglets_contenu.dart';
import 'service_admin.dart';

export 'service_admin.dart' show estAdminProvider;

/// Administration d'EquiTools Galop (visible seulement pour un compte
/// administrateur), sur le modèle d'EquiTools Dressage : codes promo,
/// Premium à vie, journal des actions.
class EcranAdmin extends StatelessWidget {
  const EcranAdmin({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Administration'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Résumé'),
              Tab(text: 'Codes promo'),
              Tab(text: 'Premium à vie'),
              Tab(text: 'Questions ratées'),
              Tab(text: 'Relecture'),
              Tab(text: 'Journal'),
            ],
          ),
        ),
        body: const SafeArea(
          child: TabBarView(children: [_OngletResume(), _OngletPromos(), _OngletVie(), OngletQuestionsRatees(), OngletRelecture(), _OngletJournal()]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Outils communs
// ---------------------------------------------------------------------------

Future<bool> _confirmer(BuildContext context, String titre, String texte, String bouton) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogue) => AlertDialog(
      title: Text(titre),
      content: Text(texte),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogue).pop(false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.of(dialogue).pop(true), child: Text(bouton)),
      ],
    ),
  );
  return ok == true;
}

/// « 31/03/2027 » → fin de journée (ms) ; null si vide ; -1 si invalide.
int? lireDateLimite(String saisie) {
  final t = saisie.trim();
  if (t.isEmpty) return null;
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(t);
  if (m == null) return -1;
  final j = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), a = int.parse(m.group(3)!);
  final d = DateTime(a, mo, j, 23, 59, 59);
  if (d.day != j || d.month != mo) return -1;
  return d.millisecondsSinceEpoch;
}

String ecrireDate(Object? ms, {bool heure = false}) {
  if (ms is! num) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  String deux(int n) => n.toString().padLeft(2, '0');
  final jour = '${deux(d.day)}/${deux(d.month)}/${d.year}';
  return heure ? '$jour ${deux(d.hour)}:${deux(d.minute)}' : jour;
}

String _pourcentage(num p) => p == p.roundToDouble() ? '${p.round()} %' : '${p.toString().replaceAll('.', ',')} %';

class _Messages extends StatelessWidget {
  const _Messages({this.erreur, this.info});

  final String? erreur;
  final String? info;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (erreur != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(erreur!, style: TextStyle(color: context.teintes.faux)),
            ),
          if (info != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(info!, style: TextStyle(color: context.teintes.accent)),
            ),
        ],
      );
}

// ---------------------------------------------------------------------------
// Résumé
// ---------------------------------------------------------------------------

class _OngletResume extends ConsumerStatefulWidget {
  const _OngletResume();

  @override
  ConsumerState<_OngletResume> createState() => _OngletResumeState();
}

class _OngletResumeState extends ConsumerState<_OngletResume> {
  Map<String, dynamic>? _resume;
  Map<String, dynamic>? _revenus;
  String? _erreur;
  String? _erreurRevenus;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'resume'});
      if (mounted) {
        setState(() {
          _resume = d;
          _erreur = null;
        });
      }
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'revenus'});
      if (mounted) {
        setState(() {
          _revenus = d;
          _erreurRevenus = null;
        });
      }
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreurRevenus = e.message);
    }
  }

  static String _euros(Object? centimes) {
    final c = (centimes as num?)?.toInt() ?? 0;
    return '${c ~/ 100},${(c % 100).toString().padLeft(2, '0')} €';
  }

  @override
  Widget build(BuildContext context) {
    final r = _resume;
    final textes = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Comptes EquiTools Galop', style: textes.titleMedium),
          _Messages(erreur: _erreur),
          if (r == null && _erreur == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (r != null)
            for (final (cle, libelle) in const [
              ('comptes', 'Comptes au total'),
              ('gratuit', 'Gratuit'),
              ('medium', 'Medium (abonnés)'),
              ('premium', 'Premium (abonnés)'),
              ('vie', 'Premium à vie'),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(libelle),
                trailing: Text('${r[cle] ?? 0}', style: textes.titleLarge),
              ),
          const SizedBox(height: 20),
          Text('Ce mois-ci (Stripe)', style: textes.titleMedium),
          if (_erreurRevenus != null) _Messages(erreur: _erreurRevenus),
          if (_revenus case final rev?) ...[
            if (rev['modeTest'] == true)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Mode test : ces montants ne sont pas réels.', style: TextStyle(color: context.teintes.faux)),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Encaissé depuis le 1er du mois'),
              subtitle: Text('${rev['paiements'] ?? 0} paiement(s), avant frais Stripe et remboursements'),
              trailing: Text(_euros(rev['totalCentimes']), style: textes.titleLarge),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('dont Medium'),
              trailing: Text(_euros((rev['parOffre'] as Map?)?['medium'])),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('dont Premium'),
              trailing: Text(_euros((rev['parOffre'] as Map?)?['premium'])),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Abonnements actifs (Medium / Premium)'),
              trailing: Text(
                '${(rev['abonnesActifs'] as Map?)?['medium'] ?? 0} / ${(rev['abonnesActifs'] as Map?)?['premium'] ?? 0}',
                style: textes.titleMedium,
              ),
            ),
          ] else if (_erreurRevenus == null)
            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          const SizedBox(height: 8),
          Text(
            'Aucune donnée personnelle ici : seulement des totaux. Le détail des paiements et les remboursements '
            'se gèrent dans le tableau de bord Stripe.',
            style: textes.bodySmall,
          ),
          const SizedBox(height: 24),
          const DiagnosticPaiement(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Codes promo (Stripe)
// ---------------------------------------------------------------------------

class _OngletPromos extends ConsumerStatefulWidget {
  const _OngletPromos();

  @override
  ConsumerState<_OngletPromos> createState() => _OngletPromosState();
}

class _OngletPromosState extends ConsumerState<_OngletPromos> {
  List<Map<String, dynamic>>? _codes;
  String? _erreur;
  String? _info;
  bool _occupe = false;

  final _code = TextEditingController();
  final _pourcent = TextEditingController();
  final _mois = TextEditingController();
  final _expire = TextEditingController();
  final _max = TextEditingController();

  /// 'once' (première facture) | 'forever' | 'repeating' (N mois).
  String _duree = 'once';

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    for (final c in [_code, _pourcent, _mois, _expire, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _charger() async {
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'promoLister'});
      if (!mounted) return;
      setState(() => _codes = [
            for (final x in (d['codes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map),
          ]);
    } on ErreurAdmin catch (e) {
      if (mounted) {
        setState(() {
          _codes = const [];
          _erreur = e.message;
        });
      }
    }
  }

  Future<void> _action(Map<String, Object?> corps, String reussite) async {
    setState(() {
        _occupe = true;
        _erreur = null;
        _info = null;
      });
    try {
      await ref.read(serviceAdminProvider).appeler(corps);
      if (mounted) setState(() => _info = reussite);
      await _charger();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  Future<void> _creer() async {
    final expire = lireDateLimite(_expire.text);
    if (expire == -1) {
      setState(() => _erreur = 'Date limite : JJ/MM/AAAA.');
      return;
    }
    await _action({
      'action': 'promoCreer',
      'code': _code.text,
      'pourcentage': double.tryParse(_pourcent.text.trim().replaceAll(',', '.')),
      'duree': _duree,
      if (_duree == 'repeating') 'mois': int.tryParse(_mois.text.trim()),
      'expire': expire,
      'maxUtilisations': int.tryParse(_max.text.trim()),
    }, 'Code promo créé.');
    if (_erreur == null) {
      for (final c in [_code, _pourcent, _mois, _expire, _max]) {
        c.clear();
      }
    }
  }

  String _resume(Map<String, dynamic> c) {
    final duree = switch (c['duree']) {
      'repeating' => 'pendant ${c['mois']} mois',
      'forever' => 'pour toujours',
      _ => 'première facture',
    };
    final max = c['maxUtilisations'];
    return [
      '-${_pourcentage((c['pourcentage'] as num?) ?? 0)} · $duree',
      'Utilisé ${c['utilisations'] ?? 0}${max == null ? '' : ' / $max'} fois',
      if (c['expire'] != null) 'À saisir avant le ${ecrireDate(c['expire'])}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final codes = _codes;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Le cavalier saisit le code sur la page de paiement Stripe (lien « Ajouter un code promotionnel »). '
          'La réduction s’applique à l’abonnement Medium ou Premium, mensuel ou annuel.',
          style: TextStyle(fontSize: 12.5),
        ),
        _Messages(erreur: _erreur, info: _info),
        const SizedBox(height: 12),
        const Text('Nouveau code', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Code (ex. NOEL26)'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 120,
              child: TextField(
                controller: _pourcent,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Réduction %'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final (valeur, texte) in const [
              ('once', 'Première facture'),
              ('forever', 'Pour toujours'),
              ('repeating', 'N mois'),
            ])
              ChoiceChip(
                label: Text(texte),
                selected: _duree == valeur,
                onSelected: (_) => setState(() => _duree = valeur),
              ),
          ],
        ),
        Row(
          children: [
            if (_duree == 'repeating') ...[
              SizedBox(
                width: 90,
                child: TextField(
                  controller: _mois,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Mois'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: TextField(
                controller: _expire,
                decoration: const InputDecoration(labelText: 'À saisir avant (JJ/MM/AAAA, facultatif)'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 130,
              child: TextField(
                controller: _max,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Utilisations max'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(onPressed: _occupe ? null : _creer, child: const Text('Créer le code')),
        ),
        const Divider(height: 32),
        Text(
          codes == null ? 'Codes' : 'Codes (${codes.length})',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        if (codes == null)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (codes.isEmpty)
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('Aucun code.'))
        else
          for (final c in codes)
            Card(
              child: SwitchListTile(
                title: Text('${c['code']}${c['actif'] == false ? ' (désactivé)' : ''}'),
                subtitle: Text(_resume(c)),
                value: c['actif'] != false,
                onChanged: _occupe
                    ? null
                    : (v) => _action(
                          {'action': 'promoActiver', 'id': c['id'], 'actif': v},
                          v ? 'Code activé.' : 'Code désactivé.',
                        ),
              ),
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Premium à vie
// ---------------------------------------------------------------------------

class _OngletVie extends ConsumerStatefulWidget {
  const _OngletVie();

  @override
  ConsumerState<_OngletVie> createState() => _OngletVieState();
}

class _OngletVieState extends ConsumerState<_OngletVie> {
  final _email = TextEditingController();
  List<Map<String, dynamic>>? _comptes;
  int _attendu = 3;
  String? _erreur;
  String? _info;
  bool _occupe = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'vieLister'});
      if (!mounted) return;
      setState(() {
        _comptes = [for (final c in (d['comptes'] as List)) Map<String, dynamic>.from(c as Map)];
        _attendu = (d['attendu'] as num?)?.toInt() ?? 3;
        _erreur = null;
      });
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  Future<void> _accorder({bool confirmer = false}) async {
    final email = _email.text.trim();
    if (email.isEmpty || _occupe) return;
    setState(() {
        _occupe = true;
        _erreur = null;
        _info = null;
      });
    try {
      await ref.read(serviceAdminProvider).appeler({
        'action': 'vieAccorder',
        'email': email,
        if (confirmer) 'confirmer': true,
      });
      _email.clear();
      if (mounted) setState(() => _info = 'Premium à vie accordé à $email.');
      await _charger();
    } on ErreurAdmin catch (e) {
      if (e.code == 'limite' && mounted) {
        final oui = await _confirmer(
          context,
          'Accorder quand même ?',
          '${e.message}\nAccorder le Premium à vie à un compte de plus ?',
          'Accorder',
        );
        if (oui && mounted) {
          setState(() => _occupe = false);
          return _accorder(confirmer: true);
        }
      } else if (mounted) {
        setState(() => _erreur = e.message);
      }
    }
    if (mounted) setState(() => _occupe = false);
  }

  Future<void> _retirer(String email) async {
    final oui = await _confirmer(
      context,
      'Retirer le Premium à vie ?',
      'Le compte $email repassera à son offre d’abonnement (Gratuit s’il n’en a pas).',
      'Retirer',
    );
    if (!oui || !mounted) return;
    setState(() {
        _occupe = true;
        _erreur = null;
        _info = null;
      });
    try {
      await ref.read(serviceAdminProvider).appeler({'action': 'vieRetirer', 'email': email});
      if (mounted) setState(() => _info = 'Premium à vie retiré à $email.');
      await _charger();
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
    if (mounted) setState(() => _occupe = false);
  }

  @override
  Widget build(BuildContext context) {
    final comptes = _comptes;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Comptes Premium à vie${comptes == null ? '' : ' (${comptes.length}/$_attendu)'}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (comptes == null && _erreur == null)
          const Center(child: CircularProgressIndicator())
        else if (comptes != null && comptes.isEmpty)
          const Text('Aucun compte.')
        else if (comptes != null)
          for (final c in comptes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.workspace_premium_outlined, color: Palette.or),
              title: Text('${c['email']}'),
              trailing: IconButton(
                tooltip: 'Retirer',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: _occupe ? null : () => _retirer('${c['email']}'),
              ),
            ),
        _Messages(erreur: _erreur, info: _info),
        const Divider(height: 32),
        Text('Accorder le Premium à vie', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text(
          'La personne doit d’abord avoir créé son compte dans l’app. Elle a alors tout le Premium, '
          'sans abonnement ni paiement.',
          style: TextStyle(fontSize: 12.5),
        ),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Adresse e-mail du compte'),
          onSubmitted: (_) => _accorder(),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(onPressed: _occupe ? null : _accorder, child: const Text('Accorder')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Journal
// ---------------------------------------------------------------------------

class _OngletJournal extends ConsumerStatefulWidget {
  const _OngletJournal();

  @override
  ConsumerState<_OngletJournal> createState() => _OngletJournalState();
}

class _OngletJournalState extends ConsumerState<_OngletJournal> {
  List<Map<String, dynamic>>? _entrees;
  String? _erreur;

  static const _libelles = {
    'vie_accorder': 'Premium à vie accordé',
    'vie_retirer': 'Premium à vie retiré',
    'promo_creer': 'Code promo créé',
    'promo_activer': 'Code promo activé',
    'promo_desactiver': 'Code promo désactivé',
    'statuts': 'Statuts de contenu modifiés',
    'correction': 'Question corrigée en ligne',
    'ajout': 'Question ajoutée en ligne',
    'correction_annulee': 'Correction annulée',
  };

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'journalLister'});
      if (!mounted) return;
      setState(() {
        _entrees = [for (final e in (d['entrees'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
        _erreur = null;
      });
    } on ErreurAdmin catch (e) {
      if (mounted) {
        setState(() {
          _entrees = const [];
          _erreur = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final entrees = _entrees;
    return RefreshIndicator(
      onRefresh: _charger,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Les 100 dernières actions d’administration.', style: TextStyle(fontSize: 12.5)),
          _Messages(erreur: _erreur),
          if (entrees == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (entrees.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Aucune action pour l’instant.'))
          else
            for (final e in entrees)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_libelles[e['action']] ?? '${e['action']}'),
                subtitle: Text([ecrireDate(e['date'], heure: true), if (e['cible'] != null) '${e['cible']}'].join(' · ')),
              ),
        ],
      ),
    );
  }
}
