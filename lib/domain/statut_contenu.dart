/// Cycle de vie d'une question ou d'une fiche : seules les publiées
/// partent vers les utilisateurs, après relecture par un enseignant.
enum StatutContenu {
  brouillon('brouillon'),
  relue('relue'),
  publiee('publiee'),
  retiree('retiree');

  const StatutContenu(this.code);

  final String code;

  static StatutContenu depuisCode(String code) {
    for (final statut in StatutContenu.values) {
      if (statut.code == code) return statut;
    }
    throw FormatException('Statut inconnu : $code');
  }

  /// Vrai si le contenu peut être montré, selon qu'on accepte ou non
  /// les contenus pas encore publiés (builds de développement).
  bool estVisible({required bool inclureBrouillons}) {
    return switch (this) {
      StatutContenu.publiee => true,
      StatutContenu.brouillon || StatutContenu.relue => inclureBrouillons,
      StatutContenu.retiree => false,
    };
  }
}
