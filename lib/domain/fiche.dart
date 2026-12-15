import 'domaine.dart';
import 'statut_contenu.dart';

/// Une fiche de révision : une notion expliquée simplement.
class Fiche {
  const Fiche({
    required this.id,
    required this.galopId,
    required this.domaine,
    required this.titre,
    required this.contenu,
    required this.rang,
    this.statut = StatutContenu.brouillon,
  });

  factory Fiche.fromJson(Map<String, dynamic> json, {required String galopId}) {
    final fiche = Fiche(
      id: json['id'] as String,
      galopId: galopId,
      domaine: Domaine.depuisCode(json['domaine'] as String),
      titre: json['titre'] as String,
      contenu: json['contenu'] as String,
      rang: json['rang'] as int,
      statut: StatutContenu.depuisCode((json['statut'] as String?) ?? 'brouillon'),
    );
    if (fiche.titre.trim().isEmpty || fiche.contenu.trim().isEmpty) {
      throw FormatException('Fiche incomplète : ${fiche.id}');
    }
    if (fiche.rang < 1) throw FormatException('Rang invalide : ${fiche.id}');
    return fiche;
  }

  final String id;
  final String galopId;
  final Domaine domaine;
  final String titre;

  /// Texte de la fiche : paragraphes séparés par une ligne vide,
  /// lignes commençant par « - » affichées en liste.
  final String contenu;

  /// Ordre d'ouverture des fiches : les plus petits rangs sont les notions
  /// de base, ouvertes en premier aux offres limitées.
  final int rang;
  final StatutContenu statut;

  /// La même fiche, avec un autre statut (relecture enregistrée en ligne).
  Fiche avecStatut(StatutContenu nouveau) => nouveau == statut
      ? this
      : Fiche(
          id: id,
          galopId: galopId,
          domaine: domaine,
          titre: titre,
          contenu: contenu,
          rang: rang,
          statut: nouveau,
        );
}
