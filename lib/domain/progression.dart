import 'domaine.dart';

class ReponseDonnee {
  const ReponseDonnee({
    required this.questionId,
    required this.galopId,
    required this.domaine,
    required this.correcte,
    required this.le,
  });

  final String questionId;
  final String galopId;
  final Domaine domaine;
  final bool correcte;
  final DateTime le;
}

class TauxDomaine {
  const TauxDomaine({required this.domaine, required this.bonnes, required this.total});

  final Domaine domaine;
  final int bonnes;
  final int total;

  /// `null` tant qu'aucune question du domaine n'a été posée.
  double? get taux => total == 0 ? null : bonnes / total;
}

/// Taux de réussite par domaine, pour un Galop. Les cinq domaines sont
/// toujours présents, dans l'ordre officiel.
List<TauxDomaine> calculerProgression(String galopId, Iterable<ReponseDonnee> reponses) {
  final bonnes = <Domaine, int>{};
  final totaux = <Domaine, int>{};
  for (final reponse in reponses) {
    if (reponse.galopId != galopId) continue;
    totaux[reponse.domaine] = (totaux[reponse.domaine] ?? 0) + 1;
    if (reponse.correcte) bonnes[reponse.domaine] = (bonnes[reponse.domaine] ?? 0) + 1;
  }
  return [
    for (final domaine in Domaine.values)
      TauxDomaine(
        domaine: domaine,
        bonnes: bonnes[domaine] ?? 0,
        total: totaux[domaine] ?? 0,
      ),
  ];
}

/// Dernière fois où chaque question a été posée, pour renouveler les quiz.
Map<String, DateTime> dernieresVues(Iterable<ReponseDonnee> reponses) {
  final vues = <String, DateTime>{};
  for (final r in reponses) {
    final avant = vues[r.questionId];
    if (avant == null || r.le.isAfter(avant)) vues[r.questionId] = r.le;
  }
  return vues;
}
