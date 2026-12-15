/// Badges gagnés en révisant. Ils sont calculés à partir de la progression ;
/// seuls ceux déjà montrés (pour ne pas les fêter deux fois) sont gardés.
enum BadgeRevision {
  serie7('serie-7', 'Une semaine de suite', '7 jours de révision d’affilée', 7),
  serie30('serie-30', 'Un mois de suite', '30 jours de révision d’affilée', 30),
  serie100('serie-100', 'Cent jours !', '100 jours de révision d’affilée', 100),
  premierExamen('examen-1', 'Premier examen blanc', 'Un examen blanc terminé', 1),
  examenReussi('examen-reussi', 'Examen blanc réussi', 'Au moins 12/20 à un examen blanc', 1),
  vingtSurVingt('quiz-20', 'Sans faute', '20/20 à un quiz', 1),
  fiches50('fiches-50', 'Grand lecteur', '50 fiches lues', 50);

  const BadgeRevision(this.code, this.titre, this.description, this.seuil);

  final String code;
  final String titre;
  final String description;
  final int seuil;
}

/// Badges mérités d'après les chiffres de la progression.
Set<BadgeRevision> badgesMerites({
  required int serie,
  required int examens,
  required bool examenReussi,
  required bool sansFaute,
  required int fichesLues,
}) =>
    {
      if (serie >= 7) BadgeRevision.serie7,
      if (serie >= 30) BadgeRevision.serie30,
      if (serie >= 100) BadgeRevision.serie100,
      if (examens >= 1) BadgeRevision.premierExamen,
      if (examenReussi) BadgeRevision.examenReussi,
      if (sansFaute) BadgeRevision.vingtSurVingt,
      if (fichesLues >= 50) BadgeRevision.fiches50,
    };
