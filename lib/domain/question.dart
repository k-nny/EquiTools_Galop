import 'domaine.dart';
import 'statut_contenu.dart';

enum TypeQuestion {
  /// Une seule bonne réponse parmi plusieurs choix.
  qcm('qcm'),

  /// Deux choix : Vrai, Faux.
  vraiFaux('vrai_faux'),

  /// Remettre des étapes dans l'ordre.
  ordre('ordre'),

  /// QCM accompagné d'un schéma de carrière.
  figure('figure');

  const TypeQuestion(this.code);

  final String code;

  static TypeQuestion depuisCode(String code) {
    for (final type in TypeQuestion.values) {
      if (type.code == code) return type;
    }
    throw FormatException('Type de question inconnu : $code');
  }
}

/// Ce que le schéma de carrière doit montrer pour une question.
class FigureCarriere {
  const FigureCarriere({
    this.lettresMasquees = const [],
    this.lettresSurlignees = const [],
    this.trace = const [],
  });

  factory FigureCarriere.fromJson(Map<String, dynamic> json) {
    return FigureCarriere(
      lettresMasquees: _listeDeTextes(json['lettres_masquees']),
      lettresSurlignees: _listeDeTextes(json['lettres_surlignees']),
      trace: _listeDeTextes(json['trace']),
    );
  }

  /// Lettres affichées « ? » : ce sont elles qu'on demande.
  final List<String> lettresMasquees;

  /// Lettres mises en valeur pour situer la question.
  final List<String> lettresSurlignees;

  /// Lettres reliées dans l'ordre par un tracé.
  final List<String> trace;

  static const lettresValides = {'A', 'K', 'E', 'H', 'C', 'M', 'B', 'F', 'X'};

  void valider(String idQuestion) {
    for (final lettre in [...lettresMasquees, ...lettresSurlignees, ...trace]) {
      if (!lettresValides.contains(lettre)) {
        throw FormatException('Lettre de carrière inconnue « $lettre » dans $idQuestion');
      }
    }
  }
}

class Question {
  const Question({
    required this.id,
    required this.galopId,
    required this.domaine,
    required this.type,
    required this.enonce,
    required this.choix,
    required this.bonneReponse,
    required this.explication,
    this.difficulte = 1,
    this.statut = StatutContenu.brouillon,
    this.figure,
  });

  factory Question.fromJson(Map<String, dynamic> json, {required String galopId}) {
    final id = json['id'] as String;
    final type = TypeQuestion.depuisCode(json['type'] as String);
    final choix = json['choix'] == null && type == TypeQuestion.vraiFaux
        ? const ['Vrai', 'Faux']
        : _listeDeTextes(json['choix']);
    final bonneReponse = json['bonne_reponse'] == null && type == TypeQuestion.ordre
        ? List<int>.generate(choix.length, (i) => i)
        : (json['bonne_reponse'] as List).cast<int>().toList();
    final figureJson = json['figure'];
    final question = Question(
      id: id,
      galopId: galopId,
      domaine: Domaine.depuisCode(json['domaine'] as String),
      type: type,
      enonce: json['enonce'] as String,
      choix: choix,
      bonneReponse: bonneReponse,
      explication: json['explication'] as String,
      difficulte: (json['difficulte'] as int?) ?? 1,
      statut: StatutContenu.depuisCode((json['statut'] as String?) ?? 'brouillon'),
      figure: figureJson == null
          ? null
          : FigureCarriere.fromJson(figureJson as Map<String, dynamic>),
    );
    question.valider();
    return question;
  }

  final String id;
  final String galopId;
  final Domaine domaine;
  final TypeQuestion type;
  final String enonce;
  final List<String> choix;

  /// QCM, vrai/faux et figure : un seul indice, celui du bon choix.
  /// Ordre : les indices des choix dans le bon ordre.
  final List<int> bonneReponse;
  final String explication;
  final int difficulte;
  final StatutContenu statut;
  final FigureCarriere? figure;

  bool get estOrdre => type == TypeQuestion.ordre;

  bool estCorrecte(List<int> reponse) {
    if (reponse.length != bonneReponse.length) return false;
    for (var i = 0; i < reponse.length; i++) {
      if (reponse[i] != bonneReponse[i]) return false;
    }
    return true;
  }

  /// Vérifie la cohérence d'une question ; lève une [FormatException] sinon.
  void valider() {
    if (enonce.trim().isEmpty) throw FormatException('Énoncé vide : $id');
    if (explication.trim().isEmpty) throw FormatException('Explication vide : $id');
    if (choix.length < 2) throw FormatException('Moins de deux choix : $id');
    if (difficulte < 1 || difficulte > 3) {
      throw FormatException('Difficulté hors de 1 à 3 : $id');
    }
    for (final indice in bonneReponse) {
      if (indice < 0 || indice >= choix.length) {
        throw FormatException('Bonne réponse hors des choix : $id');
      }
    }
    if (estOrdre) {
      if (bonneReponse.toSet().length != choix.length) {
        throw FormatException("L'ordre doit citer chaque choix une fois : $id");
      }
    } else if (bonneReponse.length != 1) {
      throw FormatException('Une seule bonne réponse attendue : $id');
    }
    if (type == TypeQuestion.figure && figure == null) {
      throw FormatException('Question de figure sans schéma : $id');
    }
    figure?.valider(id);
  }
}

List<String> _listeDeTextes(Object? valeur) {
  if (valeur == null) return const [];
  return (valeur as List).cast<String>().toList();
}
