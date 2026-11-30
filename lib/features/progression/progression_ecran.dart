import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/palette.dart';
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

    return Scaffold(
      appBar: AppBar(title: Text('Progression · ${galop.libelle}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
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
                  leading: const Icon(Icons.emoji_events_outlined, color: Palette.orFonce),
                  title: Text('${ResultatEcran.formaterNote(q.noteSur20)} / 20'),
                  subtitle: Text(_date(q.termineLe)),
                ),
            const SizedBox(height: 16),
            Text(
              'Lot 1 : la progression est gardée tant que l’app reste ouverte.',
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
