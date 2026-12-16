import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../comptes/profil_compte.dart';
import '../../design/theme.dart';
import '../../domain/choix.dart';
import '../../domain/figures/comparaison.dart';
import '../../domain/question.dart';
import '../../domain/quiz_en_cours.dart';
import '../../domain/session_quiz.dart';
import '../../state/providers.dart';
import '../../widgets/carriere_schema.dart';
import '../../widgets/dessin_carriere.dart';
import '../../widgets/schema_image.dart';
import '../fiches/fiches_ecran.dart';
import 'resultat_ecran.dart';

/// Une question à la fois ; la correction s'affiche dès la réponse.
/// Le quiz est décompté du quota du mois dès la première réponse (par le
/// serveur) : l'abandonner ensuite ne rend pas le quiz.
class QuizEcran extends ConsumerStatefulWidget {
  const QuizEcran({super.key, required this.session, this.random});

  final SessionQuiz session;

  /// Pour des tests reproductibles.
  final Random? random;

  @override
  ConsumerState<QuizEcran> createState() => _QuizEcranState();
}

class _QuizEcranState extends ConsumerState<QuizEcran> {
  late final Random _random = widget.random ?? Random();

  /// Un quiz repris commence à la première question sans réponse.
  late int _index = widget.session.prochaineQuestion;

  /// Ordre d'affichage des choix (indices d'origine), mélangé par question.
  late List<int> _affichage;

  /// Résultats des questions de dessin, par indice de question.
  final Map<int, ResultatDessin> _dessins = {};

  /// Point touché pour les questions de zone (de 0 à 1), par indice.
  final Map<int, Offset> _touches = {};

  /// Le quiz a été décompté du quota (première réponse donnée). Un quiz
  /// repris l'a déjà été.
  late bool _decompte = widget.session.nombreRepondues > 0;

  /// Décompte en cours auprès du serveur : les réponses sont bloquées.
  bool _verification = false;

  SessionQuiz get _session => widget.session;
  Question get _question => _session.questions[_index];

  @override
  void initState() {
    super.initState();
    _preparerQuestion();
  }

  void _preparerQuestion() {
    final graine = _session.graineDesChoix(_index);
    _affichage = choixAffiches(_question, graine == null ? _random : Random(graine));
  }

  /// Avant la première réponse d'un quiz qui compte : le serveur décompte
  /// le quiz du mois. S'il refuse (quota atteint, pas de connexion), on
  /// l'explique et on quitte le quiz.
  Future<bool> _decompterSiBesoin() async {
    if (_decompte || !_session.compteDansLeQuota) return true;
    setState(() => _verification = true);
    String? refus;
    try {
      final jeton = await ref.read(serviceCompteProvider).jeton();
      await ref.read(apiAbonnementProvider).commencerQuiz(
        jeton: jeton,
        galopId: _session.galopId,
        periode: _session.periode ?? 0,
        questions: [for (final q in _session.questions) q.id],
        examen: _session.estExamen,
      );
      _decompte = true;
    } on ErreurCompte catch (erreur) {
      refus = erreur.message;
    } catch (_) {
      refus = 'Impossible de joindre le serveur. Vérifie ta connexion et réessaie.';
    }
    if (!mounted) return false;
    setState(() => _verification = false);
    final message = refus;
    if (message == null) return true;
    await showDialog<void>(
      context: context,
      builder: (dialogue) => AlertDialog(
        title: const Text('Quiz impossible'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogue).pop(), child: const Text('OK')),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
    return false;
  }

  Future<void> _repondre(List<int> reponse) async {
    if (!await _decompterSiBesoin()) return;
    setState(() => _session.repondre(_index, reponse));
    if (_session.corrigeAuFurEtAMesure) {
      _session.estCorrecte(_index) == true ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    }
    _sauver();
  }

  /// Après chaque réponse : les réponses sont enregistrées sur le compte
  /// (Firestore), pour reprendre le quiz sur n'importe quel appareil. Le
  /// quiz terminé est retiré. Une panne réseau n'interrompt pas le quiz :
  /// Firestore renvoie l'écriture dès que la connexion revient.
  void _sauver() {
    if (!_session.seReprend) return;
    final uid = ref.read(compteProvider).valueOrNull?.id;
    if (uid == null) return;
    final service = ref.read(serviceCompteProvider);
    final ecriture = _session.estTerminee
        ? service.supprimerQuizEnCours(uid, _session.galopId)
        : service.sauverReponses(uid, QuizEnCours.depuisSession(_session, ref.read(horlogeProvider)()));
    ecriture.catchError((Object erreur) => debugPrint('Quiz en cours non enregistré : $erreur'));
  }

  /// Partie touchée à la place de la bonne (pour la montrer en rouge), ou null.
  ZoneSchema? _zoneToucheeParErreur() {
    final reponse = _session.reponseA(_index);
    if (reponse == null || reponse.isEmpty) return null;
    final i = reponse.first;
    if (i == _question.bonneReponse.first || i < 0 || i >= _question.zones.length) return null;
    return _question.zones[i];
  }

  Future<void> _repondreZone(double x, double y, double rapport) async {
    if (_session.estRepondue(_index) || _verification) return;
    final zone = _question.zoneTouchee(x, y, rapport: rapport);
    if (!await _decompterSiBesoin()) return;
    setState(() {
      _touches[_index] = Offset(x, y);
      _session.repondre(_index, [zone]);
    });
    _sauver();
  }

  Future<void> _repondreDessin(ResultatDessin resultat) async {
    if (!await _decompterSiBesoin()) return;
    setState(() {
      _dessins[_index] = resultat;
      // Choix 0 : « Figure réussie » ; choix 1 : « Figure à reprendre ».
      _session.repondre(_index, [resultat.reussi ? 0 : 1]);
    });
    _sauver();
  }

  void _suivante() {
    if (_index + 1 < _session.questions.length) {
      setState(() {
        _index++;
        _preparerQuestion();
      });
      return;
    }
    // Le quiz découverte (sans compte) n'entre pas dans la progression.
    if (!_session.estDecouverte) {
      ref.read(historiqueProvider.notifier).enregistrer(_session, ref.read(horlogeProvider)());
      _envoyerStatistiques();
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ResultatEcran(session: _session)),
    );
  }

  /// Statistiques anonymes (réussie ou non, par question écrite), pour
  /// repérer les questions mal comprises. Sans effet si l'envoi échoue.
  void _envoyerStatistiques() {
    if (ref.read(compteProvider).valueOrNull == null) return;
    final reponses = <String, bool>{
      for (var i = 0; i < _session.questions.length; i++)
        if (!_session.questions[i].id.startsWith('auto-') && _session.estRepondue(i))
          _session.questions[i].id: _session.estCorrecte(i)!,
    };
    if (reponses.isEmpty) return;
    () async {
      try {
        final jeton = await ref.read(serviceCompteProvider).jeton();
        await ref.read(apiAbonnementProvider).envoyerStatistiques(
              jeton: jeton,
              galopId: _session.galopId,
              reponses: reponses,
            );
      } catch (erreur) {
        debugPrint('Statistiques non envoyées : $erreur');
      }
    }();
  }

  @override
  Widget build(BuildContext context) {
    final total = _session.questions.length;
    final repondue = _session.estRepondue(_index);
    final textes = Theme.of(context).textTheme;
    final dessinEnCours = _question.estDessin && !repondue;
    // En examen blanc, la correction n'arrive qu'à la fin.
    final corrige = _session.corrigeAuFurEtAMesure;
    final illustration = _question.illustration;
    // Hauteur de la carrière à dessiner : le plus grand possible à l'écran.
    final hauteurDessin = (MediaQuery.sizeOf(context).height - 300).clamp(320.0, 560.0).toDouble();

    return Scaffold(
      appBar: AppBar(
        title: Text('${_session.estExamen ? 'Examen blanc · ' : ''}Question ${_index + 1} sur $total'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: (_index + (repondue ? 1 : 0)) / total),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // Lisible aussi sur ordinateur : colonne de 720 px au plus.
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
          // Pendant un dessin, la page ne défile pas sous le doigt.
          physics: dessinEnCours ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(
              _question.domaine.libelle.toUpperCase(),
              style: textes.labelMedium?.copyWith(
                color: context.teintes.accent,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _question.enonce,
              style: textes.bodyLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (_question.figure != null) ...[
              const SizedBox(height: 16),
              CarriereSchema(figure: _question.figure!),
            ],
            if (illustration != null && !_question.estZone) ...[
              const SizedBox(height: 16),
              SchemaImage(schema: illustration.schema, repere: illustration.repere),
            ],
            const SizedBox(height: 20),
            if (_question.estZone && illustration != null) ...[
              if (!repondue)
                Text('Touche le schéma au bon endroit.', style: textes.bodySmall),
              const SizedBox(height: 6),
              // Avec un lecteur d'écran, toucher un point précis est impossible :
              // chaque zone est aussi une action du schéma (« Choisir Garrot »).
              Semantics(
                customSemanticsActions: repondue || _verification
                    ? null
                    : {
                        for (var i = 0; i < _question.choix.length; i++)
                          CustomSemanticsAction(label: 'Choisir ${_question.choix[i]}'): () => _repondre([i]),
                      },
                child: SchemaImage(
                key: ValueKey('zone-$_index'),
                schema: illustration.schema,
                agrandissable: false,
                surToucher: repondue || _verification ? null : _repondreZone,
                calque: repondue && corrige
                    ? CalqueZone(
                        bonne: _question.zones[_question.bonneReponse.first],
                        touchee: _zoneToucheeParErreur(),
                        touche: _touches[_index],
                        juste: _session.estCorrecte(_index) == true,
                      )
                    : null,
              ),
              ),
              if (repondue && !corrige)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Réponse enregistrée.', style: textes.bodyMedium),
                ),
            ] else if (_question.estDessin)
              DessinCarriere(
                key: ValueKey('dessin-$_index'),
                figure: _question.dessin!,
                resultat: _dessins[_index],
                hauteur: hauteurDessin,
                onValide: _repondreDessin,
              )
            else if (_question.estOrdre)
              _ReponseOrdre(
                key: ValueKey('ordre-$_index'),
                question: _question,
                affichageInitial: _affichage,
                reponse: _session.reponseA(_index),
                onValider: _repondre,
                corrige: corrige,
              )
            else
              for (final indice in _affichage)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _BoutonChoix(
                    texte: _question.choix[indice],
                    etat: _etatChoix(indice),
                    onTap: repondue || _verification ? null : () => _repondre([indice]),
                  ),
                ),
            if (repondue && corrige) ...[
              const SizedBox(height: 8),
              _Correction(
                correcte: _session.estCorrecte(_index)!,
                explication: _dessins[_index] == null
                    ? '${_rappelBonneReponse()}${_question.explication}'
                    : 'Précision : ${_dessins[_index]!.score} %. ${_dessins[_index]!.conseil}\n\n${_question.explication}',
              ),
              BoutonRevoirFiche(question: _question),
              const SizedBox(height: 12),
            ],
            if (repondue) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _suivante,
                child: Text(_index + 1 < total ? 'Question suivante' : 'Voir mon résultat'),
              ),
            ],
          ],
            ),
          ),
        ),
      ),
    );
  }

  /// Après une erreur, la bonne réponse écrite en toutes lettres (et pas
  /// seulement en couleur : lisible aussi par un lecteur d'écran).
  String _rappelBonneReponse() {
    if (_session.estCorrecte(_index) != false) return '';
    if (_question.estOrdre || _question.estDessin) return '';
    if (_question.estZone) return 'Il fallait toucher : ${_question.choix[_question.bonneReponse.first]}.\n\n';
    final bonnes = [for (final i in _question.bonneReponse) _question.choix[i]];
    return 'La bonne réponse : ${bonnes.join(' ; ')}.\n\n';
  }

  _EtatChoix _etatChoix(int indice) {
    final reponse = _session.reponseA(_index);
    if (reponse == null) return _EtatChoix.neutre;
    if (!_session.corrigeAuFurEtAMesure) {
      return reponse.contains(indice) ? _EtatChoix.choisi : _EtatChoix.neutre;
    }
    if (_question.bonneReponse.contains(indice)) return _EtatChoix.juste;
    if (reponse.contains(indice)) return _EtatChoix.faux;
    return _EtatChoix.neutre;
  }
}

enum _EtatChoix { neutre, juste, faux, choisi }

class _BoutonChoix extends StatelessWidget {
  const _BoutonChoix({required this.texte, required this.etat, required this.onTap});

  final String texte;
  final _EtatChoix etat;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bordure, icone) = switch (etat) {
      _EtatChoix.neutre => (context.teintes.bordure, null),
      _EtatChoix.juste => (context.teintes.juste, Icons.check_circle),
      _EtatChoix.faux => (context.teintes.faux, Icons.cancel),
      _EtatChoix.choisi => (context.teintes.accent, Icons.radio_button_checked),
    };
    final etatLu = switch (etat) {
      _EtatChoix.juste => ', bonne réponse',
      _EtatChoix.faux => ', mauvaise réponse',
      _EtatChoix.choisi => ', choisie',
      _EtatChoix.neutre => '',
    };
    return Semantics(
      button: onTap != null,
      label: '$texte$etatLu',
      excludeSemantics: true,
      child: Material(
      color: context.teintes.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: bordure, width: etat == _EtatChoix.neutre ? 1 : 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(child: Text(texte, style: Theme.of(context).textTheme.bodyLarge)),
                if (icone != null) Icon(icone, color: bordure),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _Correction extends StatelessWidget {
  const _Correction({required this.correcte, required this.explication});

  final bool correcte;
  final String explication;

  @override
  Widget build(BuildContext context) {
    final couleur = correcte ? context.teintes.juste : context.teintes.faux;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.teintes.carte,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: couleur, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Petite animation à la correction (rebond si c'est juste).
              TweenAnimationBuilder<double>(
                tween: Tween(begin: correcte ? 0.4 : 0.8, end: 1),
                duration: Duration(milliseconds: correcte ? 600 : 250),
                curve: correcte ? Curves.elasticOut : Curves.easeOut,
                builder: (_, e, enfant) => Transform.scale(scale: e, child: enfant),
                child: Icon(correcte ? Icons.check_circle : Icons.cancel, color: couleur),
              ),
              const SizedBox(width: 8),
              Text(
                correcte ? 'Bonne réponse' : 'Pas tout à fait',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: couleur),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(explication, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// Remettre des étapes dans l'ordre par glisser-déposer.
class _ReponseOrdre extends StatefulWidget {
  const _ReponseOrdre({
    super.key,
    required this.question,
    required this.affichageInitial,
    required this.reponse,
    required this.onValider,
    this.corrige = true,
  });

  /// Montrer la correction (faux en examen blanc).
  final bool corrige;

  final Question question;
  final List<int> affichageInitial;
  final List<int>? reponse;
  final ValueChanged<List<int>> onValider;

  @override
  State<_ReponseOrdre> createState() => _ReponseOrdreState();
}

class _ReponseOrdreState extends State<_ReponseOrdre> {
  late final List<int> _ordre = [...widget.affichageInitial];

  @override
  Widget build(BuildContext context) {
    final reponse = widget.reponse;
    if (reponse != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var position = 0; position < reponse.length; position++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _BoutonChoix(
                texte: '${position + 1}. ${widget.question.choix[reponse[position]]}',
                etat: !widget.corrige
                    ? _EtatChoix.choisi
                    : reponse[position] == widget.question.bonneReponse[position]
                        ? _EtatChoix.juste
                        : _EtatChoix.faux,
                onTap: null,
              ),
            ),
          if (widget.corrige && !widget.question.estCorrecte(reponse))
            Text(
              'Bon ordre : ${widget.question.bonneReponse.map((i) => widget.question.choix[i]).join(' → ')}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fais glisser les étapes pour les remettre dans l’ordre.',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          // onReorderItem donne déjà la position finale de l'élément déplacé.
          onReorderItem: (ancien, nouveau) {
            setState(() {
              final element = _ordre.removeAt(ancien);
              _ordre.insert(nouveau, element);
            });
          },
          children: [
            for (var position = 0; position < _ordre.length; position++)
              Padding(
                key: ValueKey(_ordre[position]),
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: context.teintes.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: context.teintes.trait),
                  ),
                  child: ListTile(
                    title: Text(widget.question.choix[_ordre[position]]),
                    trailing: ReorderableDragStartListener(
                      index: position,
                      child: const Icon(Icons.drag_handle),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => widget.onValider(List<int>.of(_ordre)),
          child: const Text('Valider l’ordre'),
        ),
      ],
    );
  }
}

/// « Revoir la fiche » : ouvre la fiche qui explique la notion de la
/// question (si elle existe et est publiée).
class BoutonRevoirFiche extends ConsumerWidget {
  const BoutonRevoirFiche({super.key, required this.question});

  final Question question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = question.ficheId;
    if (id == null) return const SizedBox.shrink();
    final fiche = ref.watch(ficheParIdProvider(id));
    if (fiche == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => ouvrirFiche(context, ref, fiche),
        icon: const Icon(Icons.menu_book_outlined),
        label: Text('Revoir la fiche : ${fiche.titre}'),
      ),
    );
  }
}
