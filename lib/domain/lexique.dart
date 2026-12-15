/// Un mot du vocabulaire équestre (assets/contenu/lexique.json).
class MotLexique {
  const MotLexique({required this.mot, required this.definition, required this.galop, this.fiche});

  factory MotLexique.fromJson(Map<String, dynamic> json) => MotLexique(
        mot: json['mot'] as String,
        definition: json['definition'] as String,
        galop: json['galop'] as int,
        fiche: json['fiche'] as String?,
      );

  final String mot;
  final String definition;

  /// Galop où la notion apparaît.
  final int galop;

  /// Fiche qui développe la notion, s'il y en a une.
  final String? fiche;
}
