import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/theme.dart';
import '../../domain/examen.dart';
import '../../domain/progression.dart';
import '../../domain/question.dart';
import '../../domain/session_quiz.dart';
import '../../state/providers.dart';
import '../fiches/fiches_ecran.dart';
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
                        color: (d.taux ?? 0) >= 0.6 ? context.teintes.juste : context.teintes.faux,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
                if (ratees.length >= 2) FichesARevoir(ratees: ratees),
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
                              style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: context.teintes.juste),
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

/// Bilan : les fiches à relire en priorité, celles qui expliquent le plus
/// de questions ratées (3 au plus).
class FichesARevoir extends ConsumerWidget {
  const FichesARevoir({super.key, required this.ratees});

  final List<Question> ratees;

  /// Identifiants de fiches, de la plus utile à la moins utile.
  static List<String> priorites(List<Question> ratees, {int maximum = 3}) {
    final compte = <String, int>{};
    for (final q in ratees) {
      final id = q.ficheId;
      if (id != null) compte[id] = (compte[id] ?? 0) + 1;
    }
    final ids = compte.keys.toList()..sort((a, b) => compte[b]!.compareTo(compte[a]!));
    return ids.take(maximum).toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;
    final fiches = [
      for (final id in priorites(ratees))
        if (ref.watch(ficheParIdProvider(id)) case final fiche?) (fiche, ratees.where((q) => q.ficheId == id).length),
    ];
    if (fiches.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.teintes.carte,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.teintes.accent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb_outline, color: context.teintes.accent),
                const SizedBox(width: 8),
                Expanded(child: Text('Révise d’abord ces fiches', style: textes.titleMedium)),
              ],
            ),
            const SizedBox(height: 6),
            for (final (fiche, n) in fiches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(fiche.titre),
                subtitle: Text('$n question${n > 1 ? 's' : ''} ratée${n > 1 ? 's' : ''} sur ce sujet'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => ouvrirFiche(context, ref, fiche),
              ),
          ],
        ),
      ),
    );
  }
}
