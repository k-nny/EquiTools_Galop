/// Série de jours de révision et jours avant l'examen.
library;

/// Clé d'un jour (« 2026-12-14 »), en heure locale.
String cleJour(DateTime d) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${deux(d.month)}-${deux(d.day)}';
}

/// Nombre de jours de révision consécutifs jusqu'à aujourd'hui. Si l'élève
/// n'a pas encore révisé aujourd'hui, la série d'hier compte encore (elle
/// n'est perdue que le lendemain).
int serieActuelle(Set<String> joursActifs, DateTime maintenant) {
  var jour = DateTime(maintenant.year, maintenant.month, maintenant.day);
  if (!joursActifs.contains(cleJour(jour))) {
    jour = DateTime(jour.year, jour.month, jour.day - 1);
  }
  var serie = 0;
  while (joursActifs.contains(cleJour(jour))) {
    serie++;
    jour = DateTime(jour.year, jour.month, jour.day - 1);
  }
  return serie;
}

/// Jours de révision parmi les 7 derniers jours (aujourd'hui compris).
int joursCetteSemaine(Set<String> joursActifs, DateTime maintenant) {
  var n = 0;
  for (var i = 0; i < 7; i++) {
    if (joursActifs.contains(cleJour(DateTime(maintenant.year, maintenant.month, maintenant.day - i)))) n++;
  }
  return n;
}

/// Jours entiers avant [examen] (0 le jour même, négatif s'il est passé).
int joursAvant(DateTime examen, DateTime maintenant) {
  final a = DateTime.utc(maintenant.year, maintenant.month, maintenant.day);
  final b = DateTime.utc(examen.year, examen.month, examen.day);
  return b.difference(a).inDays;
}

/// Garde les 400 jours les plus récents : le stockage reste léger.
Set<String> avecJour(Set<String> jours, DateTime le) {
  final tous = {...jours, cleJour(le)}.toList()..sort();
  return tous.length > 400 ? tous.sublist(tous.length - 400).toSet() : tous.toSet();
}
