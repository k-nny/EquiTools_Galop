import 'fiche.dart';
import 'galop.dart';
import 'question.dart';
import 'statut_contenu.dart';

/// Tout le contenu d'un Galop : questions et fiches.
class ContenuGalop {
  const ContenuGalop({
    required this.galop,
    required this.versionProgramme,
    required this.questions,
    required this.fiches,
  });

  factory ContenuGalop.fromJson(Map<String, dynamic> json) {
    final galop = Galop(json['galop'] as int);
    final questions = (json['questions'] as List)
        .map((e) => Question.fromJson(e as Map<String, dynamic>, galopId: galop.id))
        .toList();
    final fiches = (json['fiches'] as List)
        .map((e) => Fiche.fromJson(e as Map<String, dynamic>, galopId: galop.id))
        .toList()
      ..sort((a, b) => a.rang.compareTo(b.rang));
    _verifierUnicite(questions.map((q) => q.id), 'question');
    _verifierUnicite(fiches.map((f) => f.id), 'fiche');
    _verifierUnicite(fiches.map((f) => '${f.rang}'), 'rang de fiche');
    return ContenuGalop(
      galop: galop,
      versionProgramme: json['version_programme'] as String,
      questions: questions,
      fiches: fiches,
    );
  }

  final Galop galop;

  /// Version du programme officiel FFE sur laquelle le contenu s'appuie.
  final String versionProgramme;
  final List<Question> questions;

  /// Triées par rang croissant.
  final List<Fiche> fiches;

  /// Applique les statuts enregistrés en ligne par la relecture
  /// (identifiant → statut) ; les autres gardent celui du fichier.
  ContenuGalop avecStatuts(Map<String, StatutContenu> statuts) {
    if (statuts.isEmpty) return this;
    return ContenuGalop(
      galop: galop,
      versionProgramme: versionProgramme,
      questions: [for (final q in questions) statuts[q.id] == null ? q : q.avecStatut(statuts[q.id]!)],
      fiches: [for (final f in fiches) statuts[f.id] == null ? f : f.avecStatut(statuts[f.id]!)],
    );
  }

  /// Corrections et questions ajoutées en ligne par l'administration
  /// (corrections_contenu/{galopId}). [corrections] : identifiant → champs
  /// corrigés (« enonce », « choix », « explication ») ; une entrée qui porte
  /// « nouvelle: true » est une question complète ajoutée (brouillon tant
  /// qu'elle n'est pas publiée dans l'onglet Relecture). Toute entrée
  /// illisible est ignorée.
  ContenuGalop avecCorrections(Map<String, Map<String, dynamic>> corrections) {
    if (corrections.isEmpty) return this;
    final existantes = {for (final q in questions) q.id};
    final ajoutees = <Question>[];
    for (final e in corrections.entries) {
      if (e.value['nouvelle'] != true || existantes.contains(e.key)) continue;
      try {
        final q = Question.fromJson({...e.value, 'id': e.key}, galopId: galop.id);
        q.valider();
        ajoutees.add(q);
      } catch (_) {
        // Question ajoutée illisible : ignorée.
      }
    }
    return ContenuGalop(
      galop: galop,
      versionProgramme: versionProgramme,
      questions: [
        for (final q in questions)
          if (corrections[q.id] case final c? when c['nouvelle'] != true)
            q.corrigee(
              enonce: c['enonce'] is String ? c['enonce'] as String : null,
              choix: c['choix'] is List && (c['choix'] as List).every((x) => x is String)
                  ? List<String>.from(c['choix'] as List)
                  : null,
              explication: c['explication'] is String ? c['explication'] as String : null,
            )
          else
            q,
        ...ajoutees,
      ],
      fiches: fiches,
    );
  }

  Fiche? ficheParId(String id) {
    for (final f in fiches) {
      if (f.id == id) return f;
    }
    return null;
  }

  List<Question> questionsVisibles({required bool inclureBrouillons}) => questions
      .where((q) => q.statut.estVisible(inclureBrouillons: inclureBrouillons))
      .toList();

  List<Fiche> fichesVisibles({required bool inclureBrouillons}) => fiches
      .where((f) => f.statut.estVisible(inclureBrouillons: inclureBrouillons))
      .toList();

  static void _verifierUnicite(Iterable<String> valeurs, String quoi) {
    final vus = <String>{};
    for (final valeur in valeurs) {
      if (!vus.add(valeur)) throw FormatException('Doublon de $quoi : $valeur');
    }
  }
}
