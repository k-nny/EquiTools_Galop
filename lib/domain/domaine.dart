/// Les cinq domaines d'apprentissage communs à tous les Galops FFE.
enum Domaine {
  connaissancesGenerales('connaissances_generales', 'Connaissances générales'),
  connaissanceCheval('connaissance_cheval', 'Connaissance du cheval'),
  soinsCheval('soins_cheval', "S'occuper du cheval"),
  pratiqueAPied('pratique_a_pied', 'Pratique à pied'),
  pratiqueACheval('pratique_a_cheval', 'Pratique à cheval');

  const Domaine(this.code, this.libelle);

  /// Code stocké dans le contenu JSON et dans Supabase.
  final String code;

  /// Libellé affiché à l'utilisateur.
  final String libelle;

  static Domaine depuisCode(String code) {
    for (final domaine in Domaine.values) {
      if (domaine.code == code) return domaine;
    }
    throw FormatException('Domaine inconnu : $code');
  }
}
