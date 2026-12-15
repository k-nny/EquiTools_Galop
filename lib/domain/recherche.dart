import 'bloc_fiche.dart';
import 'fiche.dart';
import 'lexique.dart';

/// Minuscules, sans accents ni ponctuation : « Épaule » → « epaule ».
String normaliser(String texte) {
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', 'ó': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u',
    'ÿ': 'y', 'œ': 'oe', 'æ': 'ae', '’': "'",
  };
  final b = StringBuffer();
  for (final c in texte.toLowerCase().split('')) {
    b.write(accents[c] ?? c);
  }
  return b.toString().replaceAll(RegExp(r"[^a-z0-9' ]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

class ResultatFiche {
  const ResultatFiche({required this.fiche, required this.extrait, required this.score});

  final Fiche fiche;

  /// Phrase de la fiche qui contient le mot cherché (vide si seul le titre
  /// correspond).
  final String extrait;
  final int score;
}

/// Fiches qui contiennent tous les mots de [requete] (titre ou texte), les
/// plus pertinentes d'abord : mot dans le titre, puis nombre d'occurrences.
List<ResultatFiche> rechercherFiches(String requete, Iterable<Fiche> fiches) {
  final mots = normaliser(requete).split(' ').where((m) => m.length >= 2).toList();
  if (mots.isEmpty) return const [];
  final resultats = <ResultatFiche>[];
  for (final fiche in fiches) {
    final titre = normaliser(fiche.titre);
    final texteBrut = sansMarques(fiche.contenu);
    final texte = normaliser(texteBrut);
    if (!mots.every((m) => titre.contains(m) || texte.contains(m))) continue;
    var score = 0;
    for (final m in mots) {
      if (titre.contains(m)) score += 50;
      score += m.allMatches(texte).length.clamp(0, 20);
    }
    resultats.add(ResultatFiche(fiche: fiche, extrait: _extrait(texteBrut, mots.first), score: score));
  }
  resultats.sort((a, b) => b.score.compareTo(a.score));
  return resultats;
}

/// La première phrase (ou ligne) qui contient [mot], raccourcie.
String _extrait(String texte, String mot) {
  for (final morceau in texte.split(RegExp(r'(?<=[.!?:])\s+|\n'))) {
    final propre = morceau.replaceAll(RegExp(r'^(#+|[-!>]|\d+\.)\s*'), '').trim();
    if (propre.isEmpty || propre.startsWith('[[')) continue;
    if (normaliser(propre).contains(mot)) {
      return propre.length > 160 ? '${propre.substring(0, 157)}…' : propre;
    }
  }
  return '';
}

/// Mots du lexique dont le mot ou la définition contient la recherche ; le
/// mot lui-même d'abord.
List<MotLexique> rechercherLexique(String requete, Iterable<MotLexique> mots) {
  final r = normaliser(requete);
  if (r.length < 2) return const [];
  final dansLeMot = [for (final m in mots) if (normaliser(m.mot).contains(r)) m];
  final dansLaDefinition = [
    for (final m in mots)
      if (!normaliser(m.mot).contains(r) && normaliser(m.definition).contains(r)) m,
  ];
  return [...dansLeMot, ...dansLaDefinition];
}
