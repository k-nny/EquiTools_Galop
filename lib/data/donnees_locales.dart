import '../domain/domaine.dart';
import '../domain/progression.dart';
import '../domain/quiz_en_cours.dart';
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

/// Ce que l'app garde sur le téléphone. Le niveau d'offre n'y est pas :
/// il vient du compte (profil Firestore mis à jour par Stripe).
class DonneesLocales {
  const DonneesLocales({
    this.galopVise = 1,
    this.trancheAge,
    this.quiz = const [],
    this.reponses = const [],
    this.revisions = const {},
    this.enCours = const {},
  });

  static const versionFormat = 1;

  /// Au-delà, les plus anciennes réponses sont oubliées (la progression
  /// reste représentative et le stockage léger).
  static const reponsesMax = 5000;

  final int galopVise;
  final TrancheAge? trancheAge;
  final List<QuizTermine> quiz;
  final List<ReponseDonnee> reponses;
  final Map<String, EtatRevision> revisions;

  /// Quiz commencés et pas terminés, un au plus par Galop (clé : galopId).
  final Map<String, QuizEnCours> enCours;

  DonneesLocales copyWith({
    int? galopVise,
    TrancheAge? trancheAge,
    List<QuizTermine>? quiz,
    List<ReponseDonnee>? reponses,
    Map<String, EtatRevision>? revisions,
    Map<String, QuizEnCours>? enCours,
  }) {
    final toutes = reponses ?? this.reponses;
    return DonneesLocales(
      galopVise: galopVise ?? this.galopVise,
      trancheAge: trancheAge ?? this.trancheAge,
      quiz: quiz ?? this.quiz,
      reponses: toutes.length > reponsesMax ? toutes.sublist(toutes.length - reponsesMax) : toutes,
      revisions: revisions ?? this.revisions,
      enCours: enCours ?? this.enCours,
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
        'en_cours': [for (final q in enCours.values) q.toJson()],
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
      enCours: _lireEnCours(json['en_cours']),
    );
  }

  /// Un quiz en cours illisible est simplement oublié (le reste des données
  /// est gardé).
  static Map<String, QuizEnCours> _lireEnCours(Object? brut) {
    final resultat = <String, QuizEnCours>{};
    for (final e in (brut as List?) ?? const []) {
      try {
        final q = QuizEnCours.fromJson(e as Map<String, dynamic>);
        resultat[q.galopId] = q;
      } on Object {
        continue;
      }
    }
    return resultat;
  }
}
