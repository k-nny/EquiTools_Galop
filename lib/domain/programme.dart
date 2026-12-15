import 'domaine.dart';
import 'fiche.dart';
import 'progression.dart';

/// Fiche conseillée pour aujourd'hui : une fiche accessible pas encore lue,
/// dans le domaine où l'élève réussit le moins (ou le moins travaillé),
/// de rang le plus bas. `null` si tout est lu.
Fiche? ficheConseillee({
  required List<Fiche> accessibles,
  required Set<String> lues,
  required List<TauxDomaine> taux,
}) {
  final nonLues = [for (final f in accessibles) if (!lues.contains(f.id)) f];
  if (nonLues.isEmpty) return null;
  // Domaine prioritaire : jamais travaillé, sinon le taux le plus bas.
  double cle(Domaine d) {
    for (final t in taux) {
      if (t.domaine == d) return t.taux ?? -1;
    }
    return -1;
  }

  nonLues.sort((a, b) {
    final c = cle(a.domaine).compareTo(cle(b.domaine));
    return c != 0 ? c : a.rang.compareTo(b.rang);
  });
  return nonLues.first;
}
