import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/theme.dart';
import '../../domain/serie.dart';
import '../../widgets/badges_widgets.dart';
import '../../domain/galop.dart';
import '../../domain/progression.dart';
import '../../state/providers.dart';
import '../quiz/resultat_ecran.dart';

class ProgressionEcran extends ConsumerWidget {
  const ProgressionEcran({super.key, required this.galop});

  final Galop galop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historique = ref.watch(historiqueProvider);
    final taux = calculerProgression(galop.id, historique.reponses);
    final quiz = historique.quiz.where((q) => q.galopId == galop.id).toList().reversed.toList();
    final textes = Theme.of(context).textTheme;
    final suivi = ref.watch(suiviProvider);
    final maintenant = ref.watch(horlogeProvider)();
    final fiches = ref.watch(contenuProvider(galop)).valueOrNull?.fichesVisibles(inclureBrouillons: inclureBrouillons) ?? const [];
    final lues = fiches.where((f) => suivi.fichesLues.contains(f.id)).length;
    final serie = serieActuelle(suivi.joursActifs, maintenant);

    return Scaffold(
      appBar: AppBar(title: Text('Progression · ${galop.libelle}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Row(
              children: [
                Expanded(child: _Chiffre(valeur: '$serie', libelle: serie > 1 ? 'jours de suite' : 'jour de suite', icone: Icons.local_fire_department)),
                const SizedBox(width: 10),
                Expanded(child: _Chiffre(valeur: '${joursCetteSemaine(suivi.joursActifs, maintenant)}/7', libelle: 'jours cette semaine', icone: Icons.calendar_today_outlined)),
                const SizedBox(width: 10),
                Expanded(child: _Chiffre(valeur: '$lues/${fiches.length}', libelle: 'fiches lues', icone: Icons.menu_book_outlined)),
              ],
            ),
            const SizedBox(height: 24),
            Text('Badges', style: textes.titleLarge),
            const SizedBox(height: 10),
            const GrilleBadges(),
            const SizedBox(height: 24),
            Text('Réussite par domaine', style: textes.titleLarge),
            const SizedBox(height: 12),
            for (final t in taux) ...[
              Row(
                children: [
                  Expanded(child: Text(t.domaine.libelle, style: textes.titleMedium)),
                  Text(
                    t.taux == null ? '—' : '${(t.taux! * 100).round()} %',
                    style: textes.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(minHeight: 10, value: t.taux ?? 0),
              ),
              const SizedBox(height: 4),
              Text(
                t.total == 0
                    ? 'Pas encore de question dans ce domaine'
                    : '${t.bonnes} bonnes réponses sur ${t.total}',
                style: textes.bodySmall,
              ),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 8),
            Text('Mes quiz', style: textes.titleLarge),
            const SizedBox(height: 8),
            if (quiz.isEmpty)
              Text('Aucun quiz terminé pour ce Galop.', style: textes.bodyMedium)
            else
              for (final q in quiz)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(q.examen ? Icons.assignment_outlined : Icons.emoji_events_outlined, color: context.teintes.accent),
                  title: Text('${q.examen ? 'Examen blanc · ' : ''}${ResultatEcran.formaterNote(q.noteSur20)} / 20'),
                  subtitle: Text(_date(q.termineLe)),
                ),
            const SizedBox(height: 16),
            Text(
              'Ta progression est enregistrée sur cet appareil.',
              style: textes.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  static String _date(DateTime d) {
    String deux(int n) => n.toString().padLeft(2, '0');
    return 'Le ${deux(d.day)}/${deux(d.month)}/${d.year} à ${deux(d.hour)} h ${deux(d.minute)}';
  }
}

class _Chiffre extends StatelessWidget {
  const _Chiffre({required this.valeur, required this.libelle, required this.icone});

  final String valeur;
  final String libelle;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(color: context.teintes.carte, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Icon(icone, color: context.teintes.accent, size: 20),
          const SizedBox(height: 4),
          Text(valeur, style: textes.titleLarge),
          Text(libelle, style: textes.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
