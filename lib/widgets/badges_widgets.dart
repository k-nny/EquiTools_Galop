import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/palette.dart';
import '../design/theme.dart';
import '../domain/badges.dart';
import '../domain/examen.dart';
import '../domain/serie.dart';
import '../state/providers.dart';

/// Badges mérités d'après la progression enregistrée sur le téléphone.
final badgesProvider = Provider<Set<BadgeRevision>>((ref) {
  final suivi = ref.watch(suiviProvider);
  final quiz = ref.watch(historiqueProvider).quiz;
  final maintenant = ref.watch(horlogeProvider)();
  final examens = quiz.where((q) => q.examen).toList();
  return badgesMerites(
    serie: serieActuelle(suivi.joursActifs, maintenant),
    examens: examens.length,
    examenReussi: examens.any((q) => q.total > 0 && q.bonnes * 20 / q.total >= ExamenBlanc.noteReussite),
    sansFaute: quiz.any((q) => !q.examen && q.total >= 20 && q.bonnes == q.total),
    fichesLues: suivi.fichesLues.length,
  );
});

IconData iconeBadge(BadgeRevision b) => switch (b) {
      BadgeRevision.serie7 || BadgeRevision.serie30 || BadgeRevision.serie100 => Icons.local_fire_department,
      BadgeRevision.premierExamen => Icons.assignment_turned_in_outlined,
      BadgeRevision.examenReussi => Icons.workspace_premium,
      BadgeRevision.vingtSurVingt => Icons.star,
      BadgeRevision.fiches50 => Icons.auto_stories,
    };

/// Entoure l'accueil : à chaque retour, fête une fois les nouveaux badges.
class GuetteurBadges extends ConsumerStatefulWidget {
  const GuetteurBadges({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<GuetteurBadges> createState() => _GuetteurBadgesState();
}

class _GuetteurBadgesState extends ConsumerState<GuetteurBadges> {
  bool _enCours = false;

  @override
  Widget build(BuildContext context) {
    final nouveaux = ref.watch(badgesProvider).where((b) => !ref.watch(suiviProvider).badgesVus.contains(b.code)).toList();
    if (nouveaux.isNotEmpty && !_enCours) {
      _enCours = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        // Seule la page du dessus fête les badges (pas sous un quiz ouvert).
        if (ModalRoute.of(context)?.isCurrent == false) {
          _enCours = false;
          return;
        }
        ref.read(suiviProvider.notifier).marquerBadgesVus(nouveaux.map((b) => b.code));
        HapticFeedback.mediumImpact();
        await showDialog<void>(context: context, builder: (_) => _DialogueBadges(badges: nouveaux));
        _enCours = false;
      });
    }
    return widget.child;
  }
}

class _DialogueBadges extends StatelessWidget {
  const _DialogueBadges({required this.badges});

  final List<BadgeRevision> badges;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(badges.length == 1 ? 'Nouveau badge !' : 'Nouveaux badges !', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in badges) ...[
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, e, enfant) => Transform.scale(scale: e, child: enfant),
              child: CircleAvatar(
                radius: 34,
                backgroundColor: Palette.or,
                child: Icon(iconeBadge(b), size: 36, color: Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            Text(b.titre, style: textes.titleMedium, textAlign: TextAlign.center),
            Text(b.description, style: textes.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 14),
          ],
        ],
      ),
      actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Super !'))],
    );
  }
}

/// Grille des badges (gagnés en couleur, à gagner en gris).
class GrilleBadges extends ConsumerWidget {
  const GrilleBadges({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gagnes = ref.watch(badgesProvider);
    final textes = Theme.of(context).textTheme;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final b in BadgeRevision.values)
          Semantics(
            label: '${b.titre} : ${b.description}${gagnes.contains(b) ? ', gagné' : ', à gagner'}',
            excludeSemantics: true,
            child: SizedBox(
              width: 96,
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: gagnes.contains(b) ? Palette.or : context.teintes.trait,
                    child: Icon(iconeBadge(b), color: gagnes.contains(b) ? Colors.white : context.teintes.texte.withValues(alpha: 0.5)),
                  ),
                  const SizedBox(height: 4),
                  Text(b.titre, style: textes.labelSmall, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
