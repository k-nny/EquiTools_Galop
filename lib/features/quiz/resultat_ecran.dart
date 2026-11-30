import 'package:flutter/material.dart';

import '../../design/palette.dart';
import '../../domain/session_quiz.dart';

class ResultatEcran extends StatelessWidget {
  const ResultatEcran({super.key, required this.session});

  final SessionQuiz session;

  String get _message {
    final note = session.noteSur20;
    if (note >= 16) return 'Excellent, ta théorie est solide.';
    if (note >= 12) return 'Bon niveau. Revois les points ratés ci-dessous.';
    return 'Continue à réviser : relis les fiches puis refais un quiz.';
  }

  static String formaterNote(double note) {
    final arrondie = (note * 2).round() / 2; // au demi-point
    return arrondie == arrondie.roundToDouble()
        ? arrondie.toStringAsFixed(0)
        : arrondie.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final ratees = session.questionsRatees;

    return Scaffold(
      appBar: AppBar(
        title: Text(session.estRevision ? 'Révision terminée' : 'Résultat'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Palette.orPale,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text(
                    '${formaterNote(session.noteSur20)} / 20',
                    style: textes.headlineMedium?.copyWith(fontSize: 44),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${session.bonnes} bonnes réponses sur ${session.questions.length}',
                    style: textes.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(_message, textAlign: TextAlign.center, style: textes.bodyLarge),
                  if (session.estRevision) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Les questions réussies reviendront plus tard, les ratées dès demain.',
                      textAlign: TextAlign.center,
                      style: textes.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (ratees.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text('À revoir', style: textes.titleLarge),
              const SizedBox(height: 8),
              for (final question in ratees)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Palette.traitFin),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(question.enonce, style: textes.titleMedium),
                        const SizedBox(height: 6),
                        Text(question.explication, style: textes.bodyMedium),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Retour à l’accueil'),
            ),
          ],
        ),
      ),
    );
  }
}
