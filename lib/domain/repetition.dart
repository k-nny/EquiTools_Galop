import 'progression.dart';

/// Une question ratée revient à J+1, puis J+3, J+7 et J+15 tant qu'elle est
/// réussie. Une erreur la renvoie à J+1. Réussie au dernier palier, elle
/// sort de la révision.
const intervallesJours = [1, 3, 7, 15];

DateTime jourDe(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime ajouterJours(DateTime jour, int jours) => DateTime(jour.year, jour.month, jour.day + jours);

class EtatRevision {
  const EtatRevision({
    required this.questionId,
    required this.galopId,
    required this.palier,
    required this.prochaineDate,
  });

  final String questionId;
  final String galopId;

  /// Indice dans [intervallesJours].
  final int palier;

  /// Jour (sans heure) à partir duquel la question est à revoir.
  final DateTime prochaineDate;
}

/// Met à jour les révisions après une série de réponses, dans l'ordre.
Map<String, EtatRevision> mettreAJourRevisions(
  Map<String, EtatRevision> etats,
  Iterable<ReponseDonnee> reponses,
) {
  final resultat = Map<String, EtatRevision>.of(etats);
  for (final reponse in reponses) {
    final jour = jourDe(reponse.le);
    final actuel = resultat[reponse.questionId];
    if (!reponse.correcte) {
      resultat[reponse.questionId] = EtatRevision(
        questionId: reponse.questionId,
        galopId: reponse.galopId,
        palier: 0,
        prochaineDate: ajouterJours(jour, intervallesJours.first),
      );
    } else if (actuel != null) {
      final palier = actuel.palier + 1;
      if (palier >= intervallesJours.length) {
        resultat.remove(reponse.questionId);
      } else {
        resultat[reponse.questionId] = EtatRevision(
          questionId: actuel.questionId,
          galopId: actuel.galopId,
          palier: palier,
          prochaineDate: ajouterJours(jour, intervallesJours[palier]),
        );
      }
    }
  }
  return resultat;
}

/// Identifiants des questions à revoir aujourd'hui pour un Galop,
/// les plus en retard d'abord.
List<String> questionsDues(
  Map<String, EtatRevision> etats,
  String galopId,
  DateTime maintenant,
) {
  final aujourdhui = jourDe(maintenant);
  final dues = etats.values
      .where((e) => e.galopId == galopId && !e.prochaineDate.isAfter(aujourdhui))
      .toList()
    ..sort((a, b) => a.prochaineDate.compareTo(b.prochaineDate));
  return [for (final e in dues) e.questionId];
}
