import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../comptes/profil_compte.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../domain/choix.dart';
import '../../domain/defi_chrono.dart';
import '../../domain/question.dart';
import '../../domain/session_quiz.dart';
import '../../state/providers.dart';
import '../quiz/quiz_ecran.dart' show BoutonRevoirFiche;
import '../quiz/resultat_ecran.dart';

/// Défi chrono : [DefiChrono.taille] questions rapides en
/// [DefiChrono.duree]. Réponse juste ou fausse affichée un instant, puis
/// question suivante. Il compte comme un quiz du mois (décompté par le
/// serveur au départ) et ne se reprend pas.
class DefiChronoEcran extends ConsumerStatefulWidget {
  const DefiChronoEcran({super.key, required this.galopId, required this.questions});

  final String galopId;

  /// Questions tirées (voir [DefiChrono.tirer]).
  final List<Question> questions;

  @override
  ConsumerState<DefiChronoEcran> createState() => _DefiChronoEcranState();
}

enum _Etape { regles, verification, jeu, fin }

class _DefiChronoEcranState extends ConsumerState<DefiChronoEcran> {
  final _random = Random();
  late final SessionQuiz _session = SessionQuiz(galopId: widget.galopId, questions: widget.questions);
  _Etape _etape = _Etape.regles;
  int _index = 0;
  late List<int> _affichage;
  int? _choisi;
  Timer? _minuteur;
  int _restantes = DefiChrono.duree.inSeconds;
  bool _record = false;
  int _points = 0;

  Question get _question => _session.questions[_index];

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Future<void> _commencer() async {
    setState(() => _etape = _Etape.verification);
    String? refus;
    try {
      final jeton = await ref.read(serviceCompteProvider).jeton();
      await ref.read(apiAbonnementProvider).commencerQuiz(
            jeton: jeton,
            galopId: widget.galopId,
            periode: 0,
            questions: [for (final q in _session.questions) q.id],
            chrono: true,
          );
    } on ErreurCompte catch (e) {
      refus = e.message;
    } catch (_) {
      refus = 'Impossible de joindre le serveur. Vérifie ta connexion et réessaie.';
    }
    if (!mounted) return;
    if (refus != null) {
      setState(() => _etape = _Etape.regles);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(refus)));
      return;
    }
    _affichage = choixAffiches(_question, _random);
    setState(() => _etape = _Etape.jeu);
    _minuteur = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _restantes--);
      if (_restantes <= 0) _terminer();
    });
  }

  void _repondre(int indice) {
    if (_choisi != null || _etape != _Etape.jeu) return;
    final juste = _question.estCorrecte([indice]);
    HapticFeedback.selectionClick();
    setState(() {
      _choisi = indice;
      _session.repondre(_index, [indice]);
    });
    // Un court instant pour voir la correction, puis la suite.
    Future<void>.delayed(Duration(milliseconds: juste ? 450 : 900), () {
      if (!mounted || _etape != _Etape.jeu) return;
      if (_index + 1 >= _session.questions.length) {
        _terminer();
      } else {
        setState(() {
          _index++;
          _choisi = null;
          _affichage = choixAffiches(_question, _random);
        });
      }
    });
  }

  void _terminer() {
    if (_etape == _Etape.fin) return;
    _minuteur?.cancel();
    final fini = _session.estTerminee;
    // Questions sans réponse à la fin du temps : comptées comme ratées.
    for (var i = 0; i < _session.questions.length; i++) {
      if (!_session.estRepondue(i)) _session.repondre(i, const [-1]);
    }
    final maintenant = ref.read(horlogeProvider)();
    _points = DefiChrono.points(bonnes: _session.bonnes, secondesRestantes: max(0, _restantes), fini: fini);
    ref.read(historiqueProvider.notifier).enregistrer(_session, maintenant);
    _record = ref.read(suiviProvider.notifier).enregistrerChrono(
          widget.galopId,
          RecordChrono(points: _points, bonnes: _session.bonnes, le: maintenant),
        );
    setState(() => _etape = _Etape.fin);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _etape != _Etape.jeu,
      onPopInvokedWithResult: (aQuitte, _) async {
        if (aQuitte || _etape != _Etape.jeu) return;
        final quitter = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            title: const Text('Arrêter le défi ?'),
            content: const Text('Le défi compte déjà comme un quiz du mois. Les questions sans réponse seront comptées comme ratées.'),
            actions: [
              TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Continuer')),
              FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Arrêter')),
            ],
          ),
        );
        if (quitter == true) _terminer();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Défi chrono'),
          bottom: _etape == _Etape.jeu
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(6),
                  child: LinearProgressIndicator(
                    value: _restantes / DefiChrono.duree.inSeconds,
                    minHeight: 6,
                    color: _restantes <= 15 ? context.teintes.faux : Palette.or,
                  ),
                )
              : null,
        ),
        body: SafeArea(
          child: switch (_etape) {
            _Etape.regles || _Etape.verification => _regles(context),
            _Etape.jeu => _jeu(context),
            _Etape.fin => _fin(context),
          },
        ),
      ),
    );
  }

  Widget _regles(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final record = ref.watch(suiviProvider).recordsChrono[widget.galopId];
    final illimite = ref.watch(offreProvider).quizParGalopParMois == null;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.timer_outlined, size: 56, color: context.teintes.accent),
        const SizedBox(height: 12),
        Text('${DefiChrono.taille} questions, ${DefiChrono.duree.inSeconds} secondes', style: textes.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(
          '10 points par bonne réponse, et un bonus de temps si tu réponds à tout avant la fin. '
          'La correction s’affiche un court instant, puis la question suivante arrive.',
          style: textes.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          illimite ? 'Avec Premium, les défis sont illimités.' : 'Le défi compte comme un quiz du mois pour ce Galop.',
          style: textes.bodySmall,
          textAlign: TextAlign.center,
        ),
        if (record != null) ...[
          const SizedBox(height: 20),
          Semantics(
            label: 'Ton record : ${record.points} points',
            child: Text('Ton record : ${record.points} points (${record.bonnes}/${DefiChrono.taille})',
                style: textes.titleMedium, textAlign: TextAlign.center),
          ),
        ],
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: _etape == _Etape.verification || widget.questions.length < DefiChrono.taille ? null : _commencer,
          icon: _etape == _Etape.verification
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.play_arrow_rounded),
          label: const Text('Commencer'),
        ),
      ],
    );
  }

  Widget _jeu(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Text('Question ${_index + 1} / ${_session.questions.length}', style: textes.labelLarge),
            const Spacer(),
            Semantics(
              liveRegion: _restantes % 10 == 0,
              label: '$_restantes secondes restantes',
              child: Text('${_restantes}s',
                  style: textes.titleLarge?.copyWith(color: _restantes <= 15 ? context.teintes.faux : context.teintes.accent)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(_question.enonce, style: textes.bodyLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        for (final indice in _affichage)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Choix(
              texte: _question.choix[indice],
              etat: _choisi == null
                  ? null
                  : _question.bonneReponse.contains(indice)
                      ? true
                      : (indice == _choisi ? false : null),
              onTap: _choisi == null ? () => _repondre(indice) : null,
            ),
          ),
      ],
    );
  }

  Widget _fin(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final ratees = _session.questionsRatees;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut,
          builder: (_, echelle, enfant) => Transform.scale(scale: echelle, child: enfant),
          child: Icon(_record ? Icons.emoji_events : Icons.timer, size: 64, color: Palette.or),
        ),
        const SizedBox(height: 8),
        Text('$_points points', style: textes.headlineMedium, textAlign: TextAlign.center),
        Text('${_session.bonnes} bonne${_session.bonnes > 1 ? 's' : ''} réponse${_session.bonnes > 1 ? 's' : ''} sur ${_session.questions.length}',
            style: textes.titleMedium, textAlign: TextAlign.center),
        if (_record)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Nouveau record !', style: textes.titleMedium?.copyWith(color: context.teintes.accent), textAlign: TextAlign.center),
          ),
        const SizedBox(height: 24),
        if (ratees.isNotEmpty) ...[
          Text('À revoir', style: textes.titleLarge),
          const SizedBox(height: 8),
          for (final q in ratees)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(q.enonce, style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text('Bonne réponse : ${ResultatEcran.bonneReponse(q)}', style: textes.bodyMedium),
                    const SizedBox(height: 4),
                    Text(q.explication, style: textes.bodySmall),
                    BoutonRevoirFiche(question: q),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 12),
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Retour à l’accueil')),
      ],
    );
  }
}

class _Choix extends StatelessWidget {
  const _Choix({required this.texte, required this.etat, required this.onTap});

  final String texte;

  /// null : neutre ; vrai : bonne réponse ; faux : réponse fausse choisie.
  final bool? etat;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final couleur = switch (etat) {
      true => context.teintes.juste,
      false => context.teintes.faux,
      null => context.teintes.bordure,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: etat == null ? context.teintes.surface : couleur.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: couleur, width: etat == null ? 1 : 2),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text(texte, style: Theme.of(context).textTheme.bodyLarge)),
                  if (etat != null) Icon(etat! ? Icons.check_circle : Icons.cancel, color: couleur, semanticLabel: etat! ? 'juste' : 'faux'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
