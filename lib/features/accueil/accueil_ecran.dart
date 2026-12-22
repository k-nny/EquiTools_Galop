import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../domain/defi_chrono.dart';
import '../../domain/examen.dart';
import '../../domain/programme.dart';
import '../../domain/serie.dart';
import '../../domain/contenu_galop.dart';
import '../../domain/galop.dart';
import '../../domain/offre.dart';
import '../../domain/generateur_carriere.dart';
import '../../domain/progression.dart';
import '../../domain/rotation.dart';
import '../../domain/question.dart';
import '../../domain/quota.dart';
import '../../domain/repetition.dart';
import '../../domain/session_quiz.dart';
import '../../state/providers.dart';
import '../../widgets/badges_widgets.dart';
import '../cartes/cartes_ecran.dart';
import '../defi/defi_chrono_ecran.dart';
import '../fiches/fiches_ecran.dart';
import '../lexique/lexique_ecran.dart';
import '../recherche/recherche_ecran.dart';
import '../infos/pages_info.dart';
import '../progression/progression_ecran.dart';
import '../quiz/quiz_ecran.dart';
import '../compte/compte_ecran.dart';
import '../offres/offres_ecran.dart';

class AccueilEcran extends ConsumerWidget {
  const AccueilEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final galop = ref.watch(galopViseProvider);
    final contenu = ref.watch(contenuProvider(galop));
    final offre = ref.watch(offreProvider);

    return GuetteurBadges(
      child: Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Image.asset('assets/images/logo.png', width: 36, height: 36, excludeFromSemantics: true),
            const SizedBox(width: 10),
            const Flexible(child: Text('EquiTools Galop', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const OffresEcran()),
            ),
            icon: Icon(Icons.workspace_premium_outlined, color: context.teintes.accent),
            label: Text(offre.libelle, style: TextStyle(color: context.teintes.accent)),
          ),
          IconButton(
            tooltip: 'Rechercher',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RechercheEcran()),
            ),
            icon: const Icon(Icons.search),
          ),
          IconButton(
            tooltip: 'Mon compte',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CompteEcran()),
            ),
            icon: Icon(
              ref.watch(compteProvider).valueOrNull == null ? Icons.person_outline : Icons.person,
            ),
          ),
          const MenuInfos(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (ref.watch(profilProvider).valueOrNull case final p? when p.planImpaye && !p.vie) ...[
            const _Bandeau(
              'Ton dernier paiement a été refusé : tes avantages sont suspendus. '
              'Règle ta facture depuis « Mon compte » pour les retrouver.',
            ),
            const SizedBox(height: 16),
          ],
          Text('Quel Galop prépares-tu ?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in Galop.cavalier)
                ChoiceChip(
                  label: Text(g.libelle),
                  selected: g == galop,
                  onSelected: (_) => ref.read(galopViseProvider.notifier).choisir(g),
                ),
            ],
          ),
          const SizedBox(height: 24),
          contenu.when(
            data: (c) => c == null ? _BientotDisponible(galop: galop) : _PanneauGalop(contenu: c),
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (erreur, _) => Text('Le contenu de ce Galop est illisible : $erreur'),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LexiqueEcran()),
            ),
            icon: const Icon(Icons.translate),
            label: const Text('Lexique équestre'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CartesEcran()),
            ),
            icon: const Icon(Icons.style_outlined),
            label: const Text('Cartes de révision'),
          ),
          const SizedBox(height: 32),
          if (inclureBrouillons)
            const _Bandeau(
              'Version de test : les questions sont des brouillons, pas encore relues par un enseignant.',
            ),
          const SizedBox(height: 8),
          Text(
            'Application indépendante, non affiliée à la Fédération française d’équitation.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      ),
    );
  }
}

class _PanneauGalop extends ConsumerWidget {
  const _PanneauGalop({required this.contenu});

  final ContenuGalop contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offre = ref.watch(offreProvider);
    final historique = ref.watch(historiqueProvider);
    final maintenant = ref.watch(horlogeProvider)();
    final galopId = contenu.galop.id;
    // Le pool change à chaque période de rotation : formulations des
    // questions, questions de carrière et figures à dessiner générées.
    final periode = numeroPeriode(maintenant);
    final ecrites = contenu.questionsVisibles(inclureBrouillons: inclureBrouillons);
    final questions = _questionsDeLaPeriode(contenu, ecrites, periode);
    final textes = Theme.of(context).textTheme;

    // Sans compte : le quiz découverte, toujours le même.
    final compte = ref.watch(compteProvider).valueOrNull;
    if (compte == null) {
      return _PanneauDecouverte(contenu: contenu, ecrites: ecrites);
    }

    // Avec un compte : le quota est compté par le serveur (profil Firestore).
    final profil = ref.watch(profilProvider).valueOrNull;
    final utilises = profil?.quizUtilises(galopId, maintenant) ?? 0;
    final restants = Quota.quizRestantsDuMois(offre, utilises);
    final peutLancer = profil != null && Quota.peutCommencer(offre, utilises);

    // Quiz commencé et pas fini (sur cet appareil ou un autre) : on le
    // reprend avec les questions de sa période, même si une nouvelle série
    // est sortie depuis.
    final enCours = ref.watch(quizEnCoursProvider).valueOrNull?[galopId];
    final reprise = enCours?.restaurer(_questionsDeLaPeriode(contenu, ecrites, enCours.periode));

    final examenPossible = offre != NiveauOffre.gratuit;
    void lancer(SessionQuiz session) => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => QuizEcran(session: session)),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Objectif(contenu: contenu, questions: questions, restants: restants, peutLancer: peutLancer),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.teintes.carte,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(contenu.galop.libelle, style: textes.headlineSmall),
              const SizedBox(height: 4),
              Text(
                profil == null
                    ? 'Quiz restants ce mois-ci : …'
                    : restants == null
                        ? 'Quiz illimités'
                        : 'Quiz restants ce mois-ci : $restants sur ${offre.quizParGalopParMois}',
                style: textes.bodyMedium,
              ),
              Text(
                'Nouvelles questions et nouvelles figures le ${_jour(debutPeriode(periode + 1))}.',
                style: textes.bodySmall,
              ),
              const SizedBox(height: 16),
              if (reprise != null) ...[
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => QuizEcran(session: reprise)),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    '${reprise.estExamen ? 'Reprendre l’examen blanc' : 'Reprendre le quiz'} '
                    '(question ${reprise.prochaineQuestion + 1} sur ${reprise.questions.length})',
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => _abandonner(context, ref, galopId),
                  child: const Text('Abandonner ce quiz'),
                ),
              ] else
                FilledButton.icon(
                  onPressed: peutLancer && questions.isNotEmpty
                      ? () {
                          final session = SessionQuiz.tirer(
                            galopId: galopId,
                            pool: questions,
                            vues: dernieresVues(historique.reponses),
                            periode: periode,
                          );
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => QuizEcran(session: session)),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Lancer un quiz'),
                ),
              if (reprise == null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: examenPossible && peutLancer && questions.isNotEmpty
                      ? () => lancer(SessionQuiz(
                            galopId: galopId,
                            questions: ExamenBlanc.tirer(questions),
                            periode: periode,
                            estExamen: true,
                          ))
                      : null,
                  icon: Icon(examenPossible ? Icons.assignment_outlined : Icons.lock_outline),
                  label: const Text('Examen blanc (${ExamenBlanc.taille} questions)'),
                ),
                const SizedBox(height: 4),
                Text(
                  examenPossible
                      ? 'Tous les domaines du programme, corrigé à la fin. Il compte comme un quiz du mois.'
                      : 'Medium et Premium : un examen blanc de ${ExamenBlanc.taille} questions, corrigé à la fin.',
                  style: textes.bodySmall,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: peutLancer
                      ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => DefiChronoEcran(galopId: galopId, questions: DefiChrono.tirer(questions)),
                          ))
                      : null,
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Défi chrono (${DefiChrono.taille} questions)'),
                ),
              ],
              if (reprise == null && profil != null && !peutLancer) ...[
                const SizedBox(height: 12),
                Text(
                  'Tu as fait tes quiz du mois pour ce Galop. Ils reviennent le 1er du mois, '
                  'ou passe en Medium ou en Premium (bouton en haut à droite) pour en faire plus.',
                  style: textes.bodyMedium,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _RevisionDuJour(
          offre: offre,
          aRevoir: [
            for (final id in questionsDues(historique.revisions, galopId, maintenant))
              ...questions.where((q) => q.id == id),
          ],
          galopId: galopId,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => FichesEcran(contenu: contenu)),
          ),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Fiches de révision'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => ProgressionEcran(galop: contenu.galop)),
          ),
          icon: const Icon(Icons.insights_outlined),
          label: const Text('Ma progression'),
        ),
      ],
    );
  }
}

/// Questions proposées pendant une période de rotation : les questions
/// écrites (dans la formulation de la période) et les questions de carrière
/// générées pour cette période.
List<Question> _questionsDeLaPeriode(ContenuGalop contenu, List<Question> ecrites, int periode) => [
      for (final q in ecrites) formulationDePeriode(q, periode),
      ...GenerateurCarriere.pourPeriode(contenu.galop, periode)
          .where((q) => q.statut.estVisible(inclureBrouillons: inclureBrouillons)),
    ];

/// Abandon d'un quiz commencé, après confirmation : il reste décompté.
Future<void> _abandonner(BuildContext context, WidgetRef ref, String galopId) async {
  final confirme = await showDialog<bool>(
    context: context,
    builder: (dialogue) => AlertDialog(
      title: const Text('Abandonner ce quiz ?'),
      content: const Text('Tu ne pourras plus le reprendre, et il reste compté dans tes quiz du mois.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogue).pop(false), child: const Text('Continuer plus tard')),
        TextButton(onPressed: () => Navigator.of(dialogue).pop(true), child: const Text('Abandonner')),
      ],
    ),
  );
  if (confirme != true) return;
  final uid = ref.read(compteProvider).valueOrNull?.id;
  if (uid == null) return;
  try {
    await ref.read(serviceCompteProvider).supprimerQuizEnCours(uid, galopId);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’abandonner le quiz pour l’instant. Réessaie.')),
      );
    }
  }
}

/// Sans compte : un quiz découverte fixe (mêmes questions, mêmes réponses),
/// pour essayer l'app. Les vrais quiz, renouvelés chaque semaine, demandent
/// un compte : leur quota est compté sur le serveur.
class _PanneauDecouverte extends StatelessWidget {
  const _PanneauDecouverte({required this.contenu, required this.ecrites});

  final ContenuGalop contenu;
  final List<Question> ecrites;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.teintes.carte,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(contenu.galop.libelle, style: textes.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Quiz découverte : ${SessionQuiz.tailleDecouverte} questions pour essayer, toujours les mêmes.',
                style: textes.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: ecrites.isEmpty
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => QuizEcran(
                              session: SessionQuiz.decouverte(galopId: contenu.galop.id, pool: ecrites),
                            ),
                          ),
                        ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Quiz découverte'),
              ),
              const SizedBox(height: 12),
              Text(
                'Crée un compte gratuit pour des quiz de ${SessionQuiz.tailleParDefaut} questions qui changent '
                'chaque semaine, et pour suivre ta progression.',
                style: textes.bodyMedium,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const CompteEcran()),
                ),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Créer un compte'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => FichesEcran(contenu: contenu)),
          ),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('Fiches de révision'),
        ),
      ],
    );
  }
}

/// Répétition espacée : réservée au Premium, sans effet sur les quotas.
class _RevisionDuJour extends StatelessWidget {
  const _RevisionDuJour({required this.offre, required this.aRevoir, required this.galopId});

  final NiveauOffre offre;
  final List<Question> aRevoir;
  final String galopId;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    if (offre != NiveauOffre.premium) {
      return Row(
        children: [
          Icon(Icons.lock_outline, color: context.teintes.accent, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Premium : les questions ratées reviennent au bon moment (J+1, J+3, J+7, J+15).',
              style: textes.bodySmall,
            ),
          ),
        ],
      );
    }
    final nombre = aRevoir.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Palette.or),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.replay_rounded, color: context.teintes.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Révision du jour', style: textes.titleMedium),
                Text(
                  nombre == 0
                      ? 'Rien à revoir aujourd’hui.'
                      : nombre == 1
                          ? '1 question à revoir'
                          : '$nombre questions à revoir',
                  style: textes.bodyMedium,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: nombre == 0
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuizEcran(
                          session: SessionQuiz(
                            galopId: galopId,
                            questions: aRevoir.take(SessionQuiz.tailleParDefaut).toList(),
                            estRevision: true,
                          ),
                        ),
                      ),
                    ),
            child: const Text('Réviser'),
          ),
        ],
      ),
    );
  }
}

String _jour(DateTime d) {
  const jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  final l = d.toLocal();
  return '${jours[l.weekday - 1]} ${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}';
}

class _BientotDisponible extends StatelessWidget {
  const _BientotDisponible({required this.galop});

  final Galop galop;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: context.teintes.trait),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Les questions du ${galop.libelle} arrivent bientôt. '
        'Commence par réviser les Galops précédents.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.teintes.carte,
        border: Border.all(color: Palette.or),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(texte, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

/// Objectif et programme du jour : date de l'examen, série de jours de
/// révision, fiche conseillée, quiz et révision du jour.
class _Objectif extends ConsumerWidget {
  const _Objectif({required this.contenu, required this.questions, required this.restants, required this.peutLancer});

  final ContenuGalop contenu;
  final List<Question> questions;
  final int? restants;
  final bool peutLancer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;
    final suivi = ref.watch(suiviProvider);
    final offre = ref.watch(offreProvider);
    final historique = ref.watch(historiqueProvider);
    final maintenant = ref.watch(horlogeProvider)();
    final serie = serieActuelle(suivi.joursActifs, maintenant);
    final date = suivi.dateExamen;
    final jours = date == null ? null : joursAvant(date, maintenant);
    final accessibles = [
      for (final f in contenu.fichesVisibles(inclureBrouillons: inclureBrouillons))
        if (Quota.ficheAccessible(offre, f)) f,
    ];
    final fiche = ficheConseillee(
      accessibles: accessibles,
      lues: suivi.fichesLues,
      taux: calculerProgression(contenu.galop.id, historique.reponses),
    );
    final aRevoir = offre == NiveauOffre.premium
        ? questionsDues(historique.revisions, contenu.galop.id, maintenant).length
        : 0;

    Future<void> choisirDate() async {
      final choisie = await showDatePicker(
        context: context,
        initialDate: date ?? maintenant.add(const Duration(days: 30)),
        firstDate: DateTime(maintenant.year, maintenant.month, maintenant.day),
        lastDate: maintenant.add(const Duration(days: 730)),
        helpText: 'Date de ton examen',
      );
      if (choisie != null) ref.read(suiviProvider.notifier).fixerExamen(choisie);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: context.teintes.trait),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_outlined, color: context.teintes.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  jours == null
                      ? 'Quand passes-tu ton ${contenu.galop.libelle} ?'
                      : jours > 1
                          ? 'J-$jours avant ton examen'
                          : jours == 1
                              ? 'Ton examen, c’est demain !'
                              : jours == 0
                                  ? 'C’est le jour J : bonne chance !'
                                  : 'Ton examen est passé : indique la prochaine date.',
                  style: textes.titleMedium,
                ),
              ),
              TextButton(onPressed: choisirDate, child: Text(date == null ? 'Choisir' : 'Modifier')),
            ],
          ),
          if (serie > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 6),
              child: Row(
                children: [
                  const Icon(Icons.local_fire_department, color: Palette.or, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    serie == 1 ? '1 jour de révision' : '$serie jours de révision de suite',
                    style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  Text('· ${joursCetteSemaine(suivi.joursActifs, maintenant)}/7 cette semaine', style: textes.bodySmall),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text('Programme du jour', style: textes.labelLarge?.copyWith(color: context.teintes.accent)),
          const SizedBox(height: 4),
          if (fiche != null)
            _EtapeProgramme(
              icone: Icons.menu_book_outlined,
              texte: 'Lire la fiche « ${fiche.titre} »',
              onTap: () => ouvrirFiche(context, ref, fiche),
            )
          else
            const _EtapeProgramme(icone: Icons.check_circle_outline, texte: 'Toutes les fiches ouvertes sont lues : relis tes favoris.'),
          _EtapeProgramme(
            icone: Icons.quiz_outlined,
            texte: peutLancer
                ? (restants == null ? 'Faire un quiz' : 'Faire un quiz ($restants restant${restants! > 1 ? 's' : ''} ce mois-ci)')
                : 'Quiz du mois faits : révise avec les fiches',
          ),
          if (aRevoir > 0) _EtapeProgramme(icone: Icons.replay_rounded, texte: 'Revoir $aRevoir question${aRevoir > 1 ? 's' : ''} ratée${aRevoir > 1 ? 's' : ''}'),
        ],
      ),
    );
  }
}

class _EtapeProgramme extends StatelessWidget {
  const _EtapeProgramme({required this.icone, required this.texte, this.onTap});

  final IconData icone;
  final String texte;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icone, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(texte, style: Theme.of(context).textTheme.bodyMedium)),
            if (onTap != null) const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
