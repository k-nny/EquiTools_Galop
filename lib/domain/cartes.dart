import 'serie.dart';

/// Cartes de révision (flashcards) : recto, verso, et une « boîte » de
/// Leitner. Une carte sue monte d'une boîte et revient plus tard ; une
/// carte ratée retourne dans la boîte 0 et revient le jour même.
class Carte {
  const Carte({
    required this.id,
    required this.recto,
    required this.verso,
    required this.galop,
    this.schema,
    this.repere,
    this.ficheId,
  });

  /// « lex:Garrot », « part:cheval:garrot »…
  final String id;
  final String recto;
  final String verso;

  /// Galop où la notion apparaît.
  final int galop;

  /// Schéma affiché au recto, avec un repère « ? » (cartes de parties).
  final String? schema;
  final ({double x, double y})? repere;
  final String? ficheId;
}

class EtatCarte {
  const EtatCarte({required this.boite, required this.prochainJour, this.erreurs = 0});

  /// Boîte 0 à 4.
  final int boite;

  /// Jour (« 2026-12-15 ») à partir duquel la carte revient.
  final String prochainJour;

  /// Nombre de fois où la carte a été ratée : les plus ratées passent avant.
  final int erreurs;

  static const intervalles = [0, 1, 3, 7, 15];

  EtatCarte apres(bool sue, DateTime le) {
    final nouvelle = sue ? (boite + 1).clamp(0, intervalles.length - 1) : 0;
    final jour = DateTime(le.year, le.month, le.day + intervalles[nouvelle]);
    return EtatCarte(boite: nouvelle, prochainJour: cleJour(jour), erreurs: erreurs + (sue ? 0 : 1));
  }

  List<Object> toJson() => [boite, prochainJour, erreurs];

  static EtatCarte? depuisJson(Object? json) {
    if (json is! List || json.length < 2) return null;
    final boite = json[0];
    final jour = json[1];
    final erreurs = json.length > 2 ? json[2] : 0;
    if (boite is! int || jour is! String || erreurs is! int) return null;
    return EtatCarte(boite: boite.clamp(0, intervalles.length - 1), prochainJour: jour, erreurs: erreurs);
  }
}

/// Paquet du jour : d'abord les cartes dues (les plus ratées en tête), puis
/// des cartes jamais vues, jusqu'à [taille].
List<Carte> paquetDuJour(List<Carte> cartes, Map<String, EtatCarte> etats, DateTime maintenant, {int taille = 20}) {
  final aujourdhui = cleJour(maintenant);
  final dues = [
    for (final c in cartes)
      if (etats[c.id] != null && etats[c.id]!.prochainJour.compareTo(aujourdhui) <= 0) c,
  ]..sort((a, b) {
      final ea = etats[a.id]!, eb = etats[b.id]!;
      final parErreurs = eb.erreurs.compareTo(ea.erreurs);
      return parErreurs != 0 ? parErreurs : ea.boite.compareTo(eb.boite);
    });
  final nouvelles = [for (final c in cartes) if (!etats.containsKey(c.id)) c];
  return [...dues, ...nouvelles].take(taille).toList();
}

/// Cartes maîtrisées (boîte 3 ou plus).
int cartesMaitrisees(Iterable<Carte> cartes, Map<String, EtatCarte> etats) =>
    cartes.where((c) => (etats[c.id]?.boite ?? 0) >= 3).length;
