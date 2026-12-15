import '../domain/cartes.dart';
import '../domain/defi_chrono.dart';
import '../domain/domaine.dart';
import '../domain/progression.dart';
import '../domain/quota.dart';
import '../domain/repetition.dart';

/// Tranche d'âge demandée au premier lancement (écran d'âge neutre).
/// Pas de date de naissance : la tranche suffit pour les règles RGPD.
enum TrancheAge {
  moinsDe15('moins_15'),
  quinzeEtPlus('15_plus');

  const TrancheAge(this.code);

  final String code;

  static TrancheAge? depuisCode(Object? code) {
    for (final t in TrancheAge.values) {
      if (t.code == code) return t;
    }
    return null;
  }
}

/// Thème d'affichage choisi dans les réglages.
enum ThemeChoisi {
  systeme('systeme'),
  clair('clair'),
  sombre('sombre');

  const ThemeChoisi(this.code);

  final String code;

  static ThemeChoisi depuisCode(Object? code) {
    for (final t in ThemeChoisi.values) {
      if (t.code == code) return t;
    }
    return ThemeChoisi.systeme;
  }
}

/// Ce que l'app garde sur le téléphone. Le niveau d'offre n'y est pas :
/// il vient du compte (profil Firestore mis à jour par Stripe).
class DonneesLocales {
  const DonneesLocales({
    this.galopVise = 1,
    this.trancheAge,
    this.quiz = const [],
    this.reponses = const [],
    this.revisions = const {},
    this.fichesLues = const {},
    this.favoris = const {},
    this.joursActifs = const {},
    this.dateExamen,
    this.theme = ThemeChoisi.systeme,
    this.tailleTexte = 1.0,
    this.recordsChrono = const {},
    this.cartes = const {},
    this.badgesVus = const {},
    this.accueilVu = false,
    this.rappelActif = false,
    this.rappelHeure = 18,
  });

  static const versionFormat = 1;

  /// Taille du texte : de 90 % à 140 %.
  static const tailleTexteMin = 0.9;
  static const tailleTexteMax = 1.4;

  /// Au-delà, les plus anciennes réponses sont oubliées (la progression
  /// reste représentative et le stockage léger).
  static const reponsesMax = 5000;

  final int galopVise;
  final TrancheAge? trancheAge;
  final List<QuizTermine> quiz;
  final List<ReponseDonnee> reponses;
  final Map<String, EtatRevision> revisions;

  /// Fiches ouvertes au moins une fois (identifiants).
  final Set<String> fichesLues;

  /// Fiches mises en favori (identifiants).
  final Set<String> favoris;

  /// Jours où l'élève a révisé (« 2026-12-14 ») : série de jours.
  final Set<String> joursActifs;

  /// Date de l'examen du Galop visé, si l'élève l'a indiquée.
  final DateTime? dateExamen;

  final ThemeChoisi theme;

  /// Facteur de taille du texte (1 : taille normale).
  final double tailleTexte;

  /// Meilleur défi chrono par Galop (identifiant du Galop).
  final Map<String, RecordChrono> recordsChrono;

  /// État des cartes de révision (flashcards), par identifiant de carte.
  final Map<String, EtatCarte> cartes;

  /// Badges déjà montrés (codes).
  final Set<String> badgesVus;

  /// Présentation de l'app déjà vue au premier lancement.
  final bool accueilVu;

  /// Rappel quotidien de révision (notification) et son heure.
  final bool rappelActif;
  final int rappelHeure;

  DonneesLocales copyWith({
    int? galopVise,
    TrancheAge? trancheAge,
    List<QuizTermine>? quiz,
    List<ReponseDonnee>? reponses,
    Map<String, EtatRevision>? revisions,
    Set<String>? fichesLues,
    Set<String>? favoris,
    Set<String>? joursActifs,
    DateTime? dateExamen,
    bool effacerDateExamen = false,
    ThemeChoisi? theme,
    double? tailleTexte,
    Map<String, RecordChrono>? recordsChrono,
    Map<String, EtatCarte>? cartes,
    Set<String>? badgesVus,
    bool? accueilVu,
    bool? rappelActif,
    int? rappelHeure,
  }) {
    final toutes = reponses ?? this.reponses;
    return DonneesLocales(
      galopVise: galopVise ?? this.galopVise,
      trancheAge: trancheAge ?? this.trancheAge,
      quiz: quiz ?? this.quiz,
      reponses: toutes.length > reponsesMax ? toutes.sublist(toutes.length - reponsesMax) : toutes,
      revisions: revisions ?? this.revisions,
      fichesLues: fichesLues ?? this.fichesLues,
      favoris: favoris ?? this.favoris,
      joursActifs: joursActifs ?? this.joursActifs,
      dateExamen: effacerDateExamen ? null : (dateExamen ?? this.dateExamen),
      theme: theme ?? this.theme,
      tailleTexte: (tailleTexte ?? this.tailleTexte).clamp(tailleTexteMin, tailleTexteMax).toDouble(),
      recordsChrono: recordsChrono ?? this.recordsChrono,
      cartes: cartes ?? this.cartes,
      badgesVus: badgesVus ?? this.badgesVus,
      accueilVu: accueilVu ?? this.accueilVu,
      rappelActif: rappelActif ?? this.rappelActif,
      rappelHeure: (rappelHeure ?? this.rappelHeure).clamp(0, 23).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': versionFormat,
        'galop_vise': galopVise,
        'tranche_age': trancheAge?.code,
        'quiz': [
          for (final q in quiz)
            {
              'galop_id': q.galopId,
              'termine_le': q.termineLe.toIso8601String(),
              'bonnes': q.bonnes,
              'total': q.total,
              if (q.examen) 'examen': true,
            },
        ],
        'reponses': [
          for (final r in reponses)
            {
              'question_id': r.questionId,
              'galop_id': r.galopId,
              'domaine': r.domaine.code,
              'correcte': r.correcte,
              'le': r.le.toIso8601String(),
            },
        ],
        'revisions': [
          for (final e in revisions.values)
            {
              'question_id': e.questionId,
              'galop_id': e.galopId,
              'palier': e.palier,
              'prochaine_date': e.prochaineDate.toIso8601String(),
            },
        ],
        'fiches_lues': fichesLues.toList(),
        'favoris': favoris.toList(),
        'jours_actifs': joursActifs.toList(),
        'date_examen': dateExamen?.toIso8601String(),
        'theme': theme.code,
        'taille_texte': tailleTexte,
        'records_chrono': {for (final e in recordsChrono.entries) e.key: e.value.toJson()},
        'cartes': {for (final e in cartes.entries) e.key: e.value.toJson()},
        'badges_vus': badgesVus.toList(),
        'accueil_vu': accueilVu,
        'rappel_actif': rappelActif,
        'rappel_heure': rappelHeure,
      };

  /// Lève une exception si le JSON est illisible : l'appelant repart
  /// alors de données vides plutôt que de planter.
  factory DonneesLocales.fromJson(Map<String, dynamic> json) {
    final galop = (json['galop_vise'] as int?) ?? 1;
    final revisions = <String, EtatRevision>{};
    for (final e in (json['revisions'] as List?) ?? const []) {
      final m = e as Map<String, dynamic>;
      final palierLu = m['palier'] as int;
      final palierMax = intervallesJours.length - 1;
      final etat = EtatRevision(
        questionId: m['question_id'] as String,
        galopId: m['galop_id'] as String,
        palier: palierLu < 0 ? 0 : (palierLu > palierMax ? palierMax : palierLu),
        prochaineDate: DateTime.parse(m['prochaine_date'] as String),
      );
      revisions[etat.questionId] = etat;
    }
    return DonneesLocales(
      galopVise: galop >= 1 && galop <= 7 ? galop : 1,
      trancheAge: TrancheAge.depuisCode(json['tranche_age']),
      quiz: [
        for (final e in (json['quiz'] as List?) ?? const [])
          QuizTermine(
            galopId: (e as Map<String, dynamic>)['galop_id'] as String,
            termineLe: DateTime.parse(e['termine_le'] as String),
            bonnes: e['bonnes'] as int,
            total: e['total'] as int,
            examen: e['examen'] == true,
          ),
      ],
      reponses: [
        for (final e in (json['reponses'] as List?) ?? const [])
          ReponseDonnee(
            questionId: (e as Map<String, dynamic>)['question_id'] as String,
            galopId: e['galop_id'] as String,
            domaine: Domaine.depuisCode(e['domaine'] as String),
            correcte: e['correcte'] as bool,
            le: DateTime.parse(e['le'] as String),
          ),
      ],
      revisions: revisions,
      fichesLues: _ensemble(json['fiches_lues']),
      favoris: _ensemble(json['favoris']),
      joursActifs: _ensemble(json['jours_actifs']),
      dateExamen: DateTime.tryParse((json['date_examen'] as String?) ?? ''),
      theme: ThemeChoisi.depuisCode(json['theme']),
      tailleTexte: ((json['taille_texte'] as num?)?.toDouble() ?? 1.0).clamp(tailleTexteMin, tailleTexteMax).toDouble(),
      recordsChrono: {
        if (json['records_chrono'] is Map)
          for (final e in (json['records_chrono'] as Map).entries)
            if (RecordChrono.depuisJson(e.value) != null) '${e.key}': RecordChrono.depuisJson(e.value)!,
      },
      cartes: {
        if (json['cartes'] is Map)
          for (final e in (json['cartes'] as Map).entries)
            if (EtatCarte.depuisJson(e.value) != null) '${e.key}': EtatCarte.depuisJson(e.value)!,
      },
      badgesVus: _ensemble(json['badges_vus']),
      // Anciennes données : l'élève connaît déjà l'app, on ne lui remontre pas l'accueil.
      accueilVu: json['accueil_vu'] == true || (!json.containsKey('accueil_vu') && json.containsKey('quiz')),
      rappelActif: json['rappel_actif'] == true,
      rappelHeure: ((json['rappel_heure'] as num?)?.toInt() ?? 18).clamp(0, 23).toInt(),
    );
  }

  static Set<String> _ensemble(Object? valeur) =>
      valeur is List ? {for (final e in valeur) if (e is String) e} : const {};
}
