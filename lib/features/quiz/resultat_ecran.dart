import 'package:flutter/material.dart';

import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../domain/examen.dart';
import '../../domain/progression.dart';
import '../../domain/question.dart';
import '../../domain/session_quiz.dart';
import 'quiz_ecran.dart';

class ResultatEcran extends StatelessWidget {
  const ResultatEcran({super.key, required this.session});

  final SessionQuiz session;

  String get _message {
    final note = session.noteSur20;
    if (session.estExamen) {
      return note >= ExamenBlanc.noteReussite
          ? 'Examen blanc réussi. Revois les domaines les plus faibles avant le jour J.'
          : 'Pas encore suffisant : relis les fiches des domaines en rouge, puis retente un examen blanc.';
    }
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

  /// La bonne réponse en toutes lettres.
  static String bonneReponse(Question q) {
    if (q.estDessin) return 'Figure à retracer.';
    if (q.estOrdre) return q.bonneReponse.map((i) => q.choix[i]).join(' → ');
    return q.choix[q.bonneReponse.first];
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final ratees = session.questionsRatees;
    final List<TauxDomaine> domaines =
        session.estExamen ? ExamenBlanc.parDomaine(session.questions, session.reponses) : const <TauxDomaine>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(session.estExamen ? 'Résultat de l’examen blanc' : session.estRevision ? 'Révision terminée' : 'Résultat'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: context.teintes.carte, borderRadius: BorderRadius.circular(20)),
                  child: Column(
                    children: [
                      Text('${formaterNote(session.noteSur20)} / 20', style: textes.headlineMedium?.copyWith(fontSize: 44)),
                      const SizedBox(height: 4),
                      Text('${session.bonnes} bonnes réponses sur ${session.questions.length}', style: textes.bodyMedium),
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
                if (domaines.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('Par domaine', style: textes.titleLarge),
                  const SizedBox(height: 8),
                  for (final d in domaines) ...[
                    Row(
                      children: [
                        Expanded(child: Text(d.domaine.libelle, style: textes.titleMedium)),
                        Text('${d.bonnes} / ${d.total}', style: textes.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        minHeight: 10,
                        value: d.taux ?? 0,
                        color: (d.taux ?? 0) >= 0.6 ? Palette.juste : Palette.faux,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
                if (ratees.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(session.estExamen ? 'La correction des erreurs' : 'À revoir', style: textes.titleLarge),
                  const SizedBox(height: 8),
                  for (final question in ratees)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        decoration: BoxDecoration(
                          border: Border.all(color: context.teintes.trait),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(question.enonce, style: textes.titleMedium),
                            const SizedBox(height: 6),
                            Text(
                              'Bonne réponse : ${bonneReponse(question)}',
                              style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: Palette.juste),
                            ),
                            const SizedBox(height: 4),
                            Text(question.explication, style: textes.bodyMedium),
                            BoutonRevoirFiche(question: question),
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
        ),
      ),
    );
  }
}
