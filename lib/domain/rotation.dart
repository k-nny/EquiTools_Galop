import 'question.dart';

/// Durée d'une période de rotation : à chaque nouvelle période, les
/// formulations des questions, les questions de carrière et les figures à
/// dessiner changent.
const dureeRotation = Duration(days: 7);

/// Début du calendrier de rotation (un lundi, à minuit UTC).
final _origine = DateTime.utc(2026, 1, 5);

/// Numéro de la période en cours.
int numeroPeriode(DateTime maintenant, {Duration duree = dureeRotation}) {
  final ecoule = maintenant.toUtc().difference(_origine);
  final periode = ecoule.inMinutes ~/ duree.inMinutes;
  return ecoule.isNegative ? periode - 1 : periode;
}

/// Empreinte stable d'un texte (FNV-1a 32 bits) : identique d'un lancement
/// à l'autre, contrairement à `hashCode`.
int empreinte(String texte) {
  var h = 0x811c9dc5;
  for (final unite in texte.codeUnits) {
    h ^= unite;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Graine de hasard propre à un Galop et une période.
int graineDePeriode(String galopId, int periode) => empreinte('$galopId/$periode');

/// La question telle qu'elle se présente pendant cette période : une de ses
/// formulations, choisie de façon stable pour la période, et différente de
/// celle de la période précédente quand il y en a plusieurs.
Question formulationDePeriode(Question question, int periode) {
  final formulations = question.formulations;
  if (formulations.length < 2) return question;
  final decalage = empreinte(question.id) % formulations.length;
  final indice = (decalage + periode) % formulations.length;
  return indice == 0 ? question : question.avecEnonce(formulations[indice]);
}

/// Date de début d'une période (pour annoncer la prochaine série).
DateTime debutPeriode(int periode, {Duration duree = dureeRotation}) =>
    _origine.add(Duration(minutes: duree.inMinutes * periode));
