/// Les trois niveaux d'offre. Une limite à `null` veut dire illimité.
///
/// Les nombres de fiches du Gratuit et du Medium sont des propositions
/// du cahier des charges, en attente de validation.
enum NiveauOffre {
  gratuit('Gratuit', quizParGalopParMois: 1, fichesParGalop: 5),
  medium('Medium', quizParGalopParMois: 3, fichesParGalop: 12),
  premium('Premium');

  const NiveauOffre(this.libelle, {this.quizParGalopParMois, this.fichesParGalop});

  final String libelle;
  final int? quizParGalopParMois;
  final int? fichesParGalop;

  /// Le premier niveau qui ouvre une fiche de ce rang.
  static NiveauOffre niveauPourFiche(int rang) {
    for (final niveau in NiveauOffre.values) {
      final limite = niveau.fichesParGalop;
      if (limite == null || rang <= limite) return niveau;
    }
    return NiveauOffre.premium;
  }
}
