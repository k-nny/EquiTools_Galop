import 'domaine.dart';
import 'figures/figure_reprise.dart';
import 'statut_contenu.dart';

enum TypeQuestion {
  /// Une seule bonne réponse parmi plusieurs choix.
  qcm('qcm'),

  /// Deux choix : Vrai, Faux.
  vraiFaux('vrai_faux'),

  /// Remettre des étapes dans l'ordre.
  ordre('ordre'),

  /// QCM accompagné d'un schéma de carrière.
  figure('figure'),

  /// Dessiner une figure au doigt sur la carrière ; le tracé est comparé à
  /// la figure attendue.
  dessin('dessin');

  const TypeQuestion(this.code);

  final String code;

  static TypeQuestion depuisCode(String code) {
    for (final type in TypeQuestion.values) {
      if (type.code == code) return type;
    }
    throw FormatException('Type de question inconnu : $code');
  }
}

/// Dimensions de carrière. Le 20 × 60 est utilisé par défaut ; le 20 × 40
/// porte lui aussi les 17 lettres (convention EquiTools Dressage).
enum TailleCarriere {
  c20x40('20x40', 40),
  c20x60('20x60', 60);

  const TailleCarriere(this.code, this.longueur);

  final String code;

  /// Longueur en mètres (la largeur est toujours de 20 m).
  final double longueur;

  static TailleCarriere depuisCode(String? code) =>
      code == '20x40' ? TailleCarriere.c20x40 : TailleCarriere.c20x60;

  /// Position de chaque lettre, en mètres : x de 0 (gauche) à 20, y de 0
  /// (C, en haut) à la longueur (A, en bas). En entrant par A, les lettres
  /// de gauche sont K, V, E, S, H ; celles de droite F, P, B, R, M ; la ligne
  /// du milieu porte D, L, X, I, G (non marquées au sol).
  Map<String, ({double x, double y})> get positions => switch (this) {
        // 20 × 40 : les 17 lettres, espacées de 7 m, comme dans EquiTools
        // Dressage (même convention de côtés que le 20 × 60).
        TailleCarriere.c20x40 => const {
            'A': (x: 10.0, y: 40.0), 'K': (x: 0.0, y: 34.0), 'V': (x: 0.0, y: 27.0), 'E': (x: 0.0, y: 20.0),
            'S': (x: 0.0, y: 13.0), 'H': (x: 0.0, y: 6.0), 'C': (x: 10.0, y: 0.0), 'M': (x: 20.0, y: 6.0),
            'R': (x: 20.0, y: 13.0), 'B': (x: 20.0, y: 20.0), 'P': (x: 20.0, y: 27.0), 'F': (x: 20.0, y: 34.0),
            'D': (x: 10.0, y: 34.0), 'L': (x: 10.0, y: 27.0), 'X': (x: 10.0, y: 20.0), 'I': (x: 10.0, y: 13.0),
            'G': (x: 10.0, y: 6.0),
          },
        TailleCarriere.c20x60 => const {
            'A': (x: 10.0, y: 60.0), 'K': (x: 0.0, y: 54.0), 'V': (x: 0.0, y: 42.0), 'E': (x: 0.0, y: 30.0),
            'S': (x: 0.0, y: 18.0), 'H': (x: 0.0, y: 6.0), 'C': (x: 10.0, y: 0.0), 'M': (x: 20.0, y: 6.0),
            'R': (x: 20.0, y: 18.0), 'B': (x: 20.0, y: 30.0), 'P': (x: 20.0, y: 42.0), 'F': (x: 20.0, y: 54.0),
            'D': (x: 10.0, y: 54.0), 'L': (x: 10.0, y: 42.0), 'X': (x: 10.0, y: 30.0), 'I': (x: 10.0, y: 18.0),
            'G': (x: 10.0, y: 6.0),
          },
      };

  /// Lettres de la ligne du milieu, qui ne sont pas matérialisées au sol.
  static const lettresDuMilieu = {'D', 'L', 'X', 'I', 'G'};
}

/// Ce que le schéma de carrière doit montrer pour une question.
class FigureCarriere {
  const FigureCarriere({
    this.taille = TailleCarriere.c20x60,
    this.lettresMasquees = const [],
    this.lettresSurlignees = const [],
    this.trace = const [],
  });

  factory FigureCarriere.fromJson(Map<String, dynamic> json) {
    return FigureCarriere(
      taille: TailleCarriere.depuisCode(json['carriere'] as String?),
      lettresMasquees: _listeDeTextes(json['lettres_masquees']),
      lettresSurlignees: _listeDeTextes(json['lettres_surlignees']),
      trace: _listeDeTextes(json['trace']),
    );
  }

  final TailleCarriere taille;

  /// Lettres affichées « ? » : ce sont elles qu'on demande.
  final List<String> lettresMasquees;

  /// Lettres mises en valeur pour situer la question.
  final List<String> lettresSurlignees;

  /// Lettres reliées dans l'ordre par un tracé.
  final List<String> trace;

  void valider(String idQuestion) {
    final valides = taille.positions.keys.toSet();
    for (final lettre in [...lettresMasquees, ...lettresSurlignees, ...trace]) {
      if (!valides.contains(lettre)) {
        throw FormatException('Lettre « $lettre » absente d’une carrière ${taille.code} dans $idQuestion');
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
    this.variantes = const [],
    this.dessin,
  });

  /// Question de dessin : la bonne « réponse » est la figure réussie.
  factory Question.dessin({
    required String id,
    required String galopId,
    required FigureReprise figure,
    required String explication,
    int difficulte = 2,
    StatutContenu statut = StatutContenu.brouillon,
  }) {
    return Question(
      id: id,
      galopId: galopId,
      domaine: Domaine.pratiqueACheval,
      type: TypeQuestion.dessin,
      enonce: figure.consigne,
      choix: const ['Figure réussie', 'Figure à reprendre'],
      bonneReponse: const [0],
      explication: explication,
      difficulte: difficulte,
      statut: statut,
      dessin: figure,
    );
  }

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
      variantes: _listeDeTextes(json['variantes']),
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

  /// Autres formulations de l'énoncé, même réponse. Une formulation est
  /// choisie à chaque période de rotation.
  final List<String> variantes;

  /// Figure attendue, pour une question de dessin.
  final FigureReprise? dessin;

  bool get estOrdre => type == TypeQuestion.ordre;

  bool get estDessin => type == TypeQuestion.dessin;

  /// Toutes les formulations : l'énoncé principal puis les variantes.
  List<String> get formulations => [enonce, ...variantes];

  /// La même question, avec une autre formulation.
  Question avecEnonce(String nouvelEnonce) => Question(
        id: id,
        galopId: galopId,
        domaine: domaine,
        type: type,
        enonce: nouvelEnonce,
        choix: choix,
        bonneReponse: bonneReponse,
        explication: explication,
        difficulte: difficulte,
        statut: statut,
        figure: figure,
        variantes: variantes,
        dessin: dessin,
      );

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
    if (type == TypeQuestion.dessin && dessin == null) {
      throw FormatException('Question de dessin sans figure attendue : $id');
    }
    for (final variante in variantes) {
      if (variante.trim().isEmpty) throw FormatException('Variante vide : $id');
    }
    figure?.valider(id);
  }
}

List<String> _listeDeTextes(Object? valeur) {
  if (valeur == null) return const [];
  return (valeur as List).cast<String>().toList();
}
