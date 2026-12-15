import 'dart:math';

import 'domaine.dart';
import 'progression.dart';
import 'question.dart';

/// Examen blanc : un quiz plus long, qui couvre tous les domaines du
/// programme, corrigé seulement à la fin.
abstract final class ExamenBlanc {
  static const taille = 30;

  /// Note minimale, sur 20, pour considérer l'examen blanc réussi.
  static const noteReussite = 12;

  /// Tire [taille] questions réparties entre les domaines, au prorata des
  /// questions disponibles, avec au moins 3 questions par domaine présent.
  /// Les questions de dessin sont écartées (corrigées à part).
  static List<Question> tirer(List<Question> pool, {Random? random, int taille = taille}) {
    final hasard = random ?? Random();
    final parDomaine = <Domaine, List<Question>>{};
    for (final q in pool) {
      if (q.estDessin) continue;
      parDomaine.putIfAbsent(q.domaine, () => []).add(q);
    }
    if (parDomaine.isEmpty) return const [];
    for (final liste in parDomaine.values) {
      liste.shuffle(hasard);
      // Les questions plus difficiles d'abord : un examen exigeant.
      liste.sort((a, b) => b.difficulte.compareTo(a.difficulte));
    }
    final total = parDomaine.values.fold<int>(0, (n, l) => n + l.length);
    final cible = min(taille, total);
    final quotas = <Domaine, int>{
      for (final e in parDomaine.entries) e.key: min(e.value.length, max(3, (cible * e.value.length / total).round())),
    };
    // Ajuste au nombre visé : on retire aux plus gros domaines, ou on ajoute.
    int somme() => quotas.values.fold(0, (a, b) => a + b);
    while (somme() > cible) {
      final plusGros = quotas.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      quotas[plusGros] = quotas[plusGros]! - 1;
    }
    var garde = 0;
    while (somme() < cible && garde++ < 1000) {
      for (final d in quotas.keys) {
        if (somme() >= cible) break;
        if (quotas[d]! < parDomaine[d]!.length) quotas[d] = quotas[d]! + 1;
      }
    }
    final choisies = [
      for (final e in quotas.entries) ...parDomaine[e.key]!.take(e.value),
    ]..shuffle(hasard);
    return choisies;
  }

  /// Taux de réussite par domaine pour un examen terminé.
  static List<TauxDomaine> parDomaine(List<Question> questions, Map<int, List<int>> reponses) {
    final bonnes = <Domaine, int>{};
    final totaux = <Domaine, int>{};
    for (var i = 0; i < questions.length; i++) {
      final d = questions[i].domaine;
      totaux[d] = (totaux[d] ?? 0) + 1;
      final r = reponses[i];
      if (r != null && questions[i].estCorrecte(r)) bonnes[d] = (bonnes[d] ?? 0) + 1;
    }
    return [
      for (final d in Domaine.values)
        if ((totaux[d] ?? 0) > 0) TauxDomaine(domaine: d, bonnes: bonnes[d] ?? 0, total: totaux[d]!),
    ];
  }
}
