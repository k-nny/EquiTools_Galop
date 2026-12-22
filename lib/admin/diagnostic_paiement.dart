import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/theme.dart';
import 'service_admin.dart';

/// Diagnostic du paiement (administration, onglet Résumé) : ce qui est bien
/// réglé entre Vercel et Stripe, et ce qu'il faut corriger. Le serveur ne
/// renvoie aucun secret.
class DiagnosticPaiement extends ConsumerStatefulWidget {
  const DiagnosticPaiement({super.key});

  @override
  ConsumerState<DiagnosticPaiement> createState() => _DiagnosticPaiementState();
}

class _DiagnosticPaiementState extends ConsumerState<DiagnosticPaiement> {
  Map<String, dynamic>? _resultat;
  String? _erreur;
  bool _enCours = false;

  Future<void> _verifier() async {
    setState(() => _enCours = true);
    try {
      final d = await ref.read(serviceAdminProvider).appeler({'action': 'diagnosticPaiement'});
      if (mounted) {
        setState(() {
          _resultat = d;
          _erreur = null;
        });
      }
    } on ErreurAdmin catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  static String _evenement(Object? trace) {
    if (trace is! Map || trace['le'] is! num) return 'aucun';
    final d = DateTime.fromMillisecondsSinceEpoch((trace['le'] as num).toInt());
    String deux(int n) => n.toString().padLeft(2, '0');
    return '${trace['type']}, le ${deux(d.day)}/${deux(d.month)}/${d.year} à ${deux(d.hour)}:${deux(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final teintes = context.teintes;
    final r = _resultat;
    final points = [
      for (final p in (r?['points'] as List?) ?? const []) Map<String, dynamic>.from(p as Map),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Configuration du paiement', style: textes.titleMedium),
        const SizedBox(height: 4),
        Text('Vérifie les prix, le webhook et le portail Stripe de ce site.', style: textes.bodySmall),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _enCours ? null : _verifier,
          icon: const Icon(Icons.fact_check_outlined),
          label: Text(_enCours ? 'Vérification…' : 'Vérifier le paiement'),
        ),
        if (_erreur != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_erreur!, style: TextStyle(color: teintes.faux)),
          ),
        for (final p in points)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: switch (p['etat']) {
              'ok' => Icon(Icons.check_circle, color: teintes.juste, semanticLabel: 'Correct'),
              'attention' => Icon(Icons.warning_amber, color: teintes.accent, semanticLabel: 'À vérifier'),
              _ => Icon(Icons.error, color: teintes.faux, semanticLabel: 'À corriger'),
            },
            title: Text('${p['titre']}'),
            subtitle: Text(
              p['titre'] == 'Dernier événement reçu' && p['etat'] == 'ok'
                  ? 'Reçu : ${_evenement(r?['dernier'])}. Appliqué à un compte Galop : ${_evenement(r?['dernierApplique'])}.'
                  : '${p['detail'] ?? ''}',
            ),
          ),
      ],
    );
  }
}
