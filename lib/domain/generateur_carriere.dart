import 'dart:math';

import 'domaine.dart';
import 'figures/figure_reprise.dart';
import 'galop.dart';
import 'question.dart';
import 'rotation.dart';
import 'statut_contenu.dart';

/// Génère les questions de carrière (QCM sur schéma) et les figures à
/// dessiner. Elles changent à chaque période de rotation : autres lettres,
/// autres figures, autre main. Toujours sur une carrière de 20 × 60, la
/// seule qui porte toutes les lettres.
///
/// Les identifiants sont stables pour une même question (même famille,
/// mêmes lettres), pour que l'historique « déjà vue » fonctionne.
abstract final class GenerateurCarriere {
  static const taille = TailleCarriere.c20x60;
  static const gauche = ['K', 'V', 'E', 'S', 'H']; // de A vers C, en entrant par A
  static const droite = ['F', 'P', 'B', 'R', 'M'];
  static const milieu = ['D', 'L', 'X', 'I', 'G'];
  static const _toutes = [...gauche, ...droite, ...milieu, 'A', 'C'];

  static String face(String l) {
    final ig = gauche.indexOf(l);
    if (ig >= 0) return droite[ig];
    final id = droite.indexOf(l);
    if (id >= 0) return gauche[id];
    if (l == 'A') return 'C';
    if (l == 'C') return 'A';
    throw ArgumentError(l);
  }

  /// Nombre de questions générées par période, selon le Galop.
  static int nombreQcm(Galop galop) => galop.niveau <= 4 ? 6 : 2;
  static int nombreDessins(Galop galop) => galop.niveau == 1 ? 3 : 4;

  static List<Question> pourPeriode(
    Galop galop,
    int periode, {
    StatutContenu statut = StatutContenu.brouillon,
  }) {
    final hasard = Random(graineDePeriode(galop.id, periode));
    final qcm = _qcm(galop, statut)..shuffle(hasard);
    final dessins = _dessins(galop, statut)..shuffle(hasard);
    return [...qcm.take(nombreQcm(galop)), ...dessins.take(nombreDessins(galop))];
  }

  // ---------------------------------------------------------------------
  // QCM sur schéma
  // ---------------------------------------------------------------------

  static List<String> _autres(String bonne, List<String> preferees, {List<String> exclues = const []}) {
    final resultat = <String>[];
    for (final l in [...preferees, ..._toutes]) {
      if (l != bonne && !exclues.contains(l) && !resultat.contains(l)) resultat.add(l);
      if (resultat.length == 5) break;
    }
    return resultat;
  }

  static Question _figure({
    required Galop galop,
    required String id,
    required String enonce,
    required String bonne,
    required List<String> mauvaises,
    required String explication,
    required FigureCarriere schema,
    required int difficulte,
    required StatutContenu statut,
  }) {
    final q = Question(
      id: 'auto-g${galop.niveau}-$id',
      galopId: galop.id,
      domaine: Domaine.pratiqueACheval,
      type: TypeQuestion.figure,
      enonce: enonce,
      choix: [bonne, ...mauvaises],
      bonneReponse: const [0],
      explication: explication,
      difficulte: difficulte,
      statut: statut,
      figure: schema,
    );
    q.valider();
    return q;
  }

  static List<Question> _qcm(Galop galop, StatutContenu statut) {
    final n = galop.niveau;
    final questions = <Question>[];

    if (n <= 3) {
      for (final (cote, nom) in [(gauche, 'gauche'), (droite, 'droite')]) {
        for (var i = 1; i < cote.length - 1; i++) {
          final lettre = cote[i];
          questions.add(_figure(
            galop: galop,
            id: 'entre-${lettre.toLowerCase()}',
            enonce: 'En entrant par A, sur le grand côté de $nom, quelle lettre se trouve entre ${cote[i - 1]} et ${cote[i + 1]} ?',
            bonne: lettre,
            // Les deux lettres citées dans l'énoncé ne servent pas de leurres.
            mauvaises: _autres(lettre, [face(lettre), ...cote], exclues: [cote[i - 1], cote[i + 1], 'A']),
            explication: 'En entrant par A : K, V, E, S, H à gauche ; F, P, B, R, M à droite. '
                'Entre ${cote[i - 1]} et ${cote[i + 1]}, c’est $lettre, en face de ${face(lettre)}.',
            schema: FigureCarriere(lettresMasquees: [lettre], lettresSurlignees: [cote[i - 1], cote[i + 1]]),
            difficulte: 1,
            statut: statut,
          ));
        }
      }
      for (final lettre in [...gauche, ...droite, 'A']) {
        final f = face(lettre);
        questions.add(_figure(
          galop: galop,
          id: 'face-${lettre.toLowerCase()}',
          enonce: 'Quelle lettre se trouve exactement en face de $lettre ?',
          bonne: f,
          mauvaises: _autres(f, [...gauche, ...droite], exclues: [lettre]),
          explication: 'Les lettres vont par paires face à face : K-F, V-P, E-B, S-R, H-M, et A-C.',
          schema: FigureCarriere(lettresMasquees: [f], lettresSurlignees: [lettre]),
          difficulte: 1,
          statut: statut,
        ));
      }
    }

    if (n >= 2 && n <= 4) {
      for (var i = 0; i < milieu.length; i++) {
        final m = milieu[i];
        questions.add(_figure(
          galop: galop,
          id: 'milieu-${m.toLowerCase()}',
          enonce: 'Quel point de la ligne du milieu se trouve à hauteur de ${gauche[i]} et de ${droite[i]} ?',
          bonne: m,
          mauvaises: _autres(m, [...milieu, 'A', 'C'], exclues: [gauche[i], droite[i]]),
          explication: 'De A vers C, la ligne du milieu porte D (K-F), L (V-P), X (E-B), I (S-R) et G (H-M). '
              'Ces points ne sont pas marqués au sol.',
          schema: FigureCarriere(lettresMasquees: [m], lettresSurlignees: [gauche[i], droite[i]]),
          difficulte: 2,
          statut: statut,
        ));
      }
      for (final (depart, arrivee) in [('K', 'M'), ('M', 'K'), ('F', 'H'), ('H', 'F')]) {
        questions.add(_figure(
          galop: galop,
          id: 'diag-${depart.toLowerCase()}',
          enonce: 'Changement de main par la grande diagonale à partir de $depart : par quelle lettre reprends-tu la piste ?',
          bonne: arrivee,
          mauvaises: _autres(arrivee, [face(depart), face(arrivee), 'B', 'E', 'S', 'V'], exclues: [depart]),
          explication: 'La grande diagonale relie deux coins opposés en passant par X : $depart, X, $arrivee.',
          schema: FigureCarriere(trace: [depart, 'X', arrivee], lettresMasquees: [arrivee], lettresSurlignees: [depart]),
          difficulte: 2,
          statut: statut,
        ));
      }
    }

    if (n == 3) {
      for (var i = 0; i < milieu.length - 1; i++) {
        final (a, b) = (milieu[i], milieu[i + 1]);
        questions.add(_figure(
          galop: galop,
          id: 'apres-${a.toLowerCase()}',
          enonce: 'En remontant la ligne du milieu depuis A, quel point rencontres-tu juste après $a ?',
          bonne: b,
          mauvaises: _autres(b, [...milieu, 'C', 'B'], exclues: [a]),
          explication: 'Depuis A, la ligne du milieu passe par D, L, X, I et G avant C.',
          schema: FigureCarriere(trace: ['A', a, b], lettresMasquees: [b], lettresSurlignees: [a]),
          difficulte: 2,
          statut: statut,
        ));
      }
    }

    if (n >= 4 && n <= 5) {
      final distances = <(String, String, String, List<String>, String)>[
        ('k-v', 'K', 'V', ['12 m', '6 m', '10 m', '20 m', '15 m'], 'Sur un grand côté de 20 × 60 : 6 m jusqu’à la lettre de coin, puis 12 m entre deux lettres.'),
        ('a-x', 'A', 'X', ['30 m', '20 m', '40 m', '24 m', '60 m'], 'X est le centre : à mi-longueur, 30 m de A.'),
        ('a-d', 'A', 'D', ['6 m', '10 m', '12 m', '3 m', '20 m'], 'D est à hauteur de K et F, à 6 m du petit côté.'),
        ('e-b', 'E', 'B', ['20 m', '10 m', '30 m', '12 m', '40 m'], 'E et B se font face : la largeur de la carrière, 20 m.'),
        ('h-c', 'H', 'C', ['6 m du petit côté', '10 m du petit côté', '12 m du petit côté', '3 m du petit côté', 'Sur le petit côté'], 'H est une lettre de coin : à 6 m du petit côté.'),
      ];
      for (final (id, a, b, choix, explication) in distances) {
        questions.add(_figure(
          galop: galop,
          id: 'distance-$id',
          enonce: id == 'h-c'
              ? 'Dans une carrière de 20 × 60, où se trouve H par rapport au petit côté C ?'
              : 'Dans une carrière de 20 × 60, quelle distance sépare $a de $b ?',
          bonne: choix.first,
          mauvaises: choix.sublist(1),
          explication: explication,
          schema: FigureCarriere(lettresSurlignees: [a, b]),
          difficulte: 3,
          statut: statut,
        ));
      }
    }
    if (n >= 5) {
      final reprise = <(String, String, String, List<String>, String, List<String>)>[
        ('entree', 'A', 'Par quelle lettre entre-t-on dans la carrière pour commencer une reprise de dressage ?',
            ['C', 'X', 'K', 'F', 'E'], 'On entre par A, puis on rejoint la ligne du milieu.', ['D']),
        ('salut', 'X', 'Après l’entrée en A, où le cavalier s’arrête-t-il en général pour saluer le jury ?',
            ['L', 'I', 'G', 'D', 'C'], 'L’arrêt et le salut se font en X, au centre, face au juge principal placé en C.', ['A', 'C']),
        ('juge', 'C', 'Derrière quelle lettre le juge principal est-il placé ?', ['A', 'X', 'B', 'E', 'G'],
            'Le juge principal est assis derrière C, face à l’entrée, dans l’axe de la ligne du milieu.', ['A']),
        ('hauteur-l', 'L', 'Sur la ligne du milieu, quel point est à hauteur de V et de P ?', ['X', 'D', 'I', 'G', 'E'],
            'D (K-F), L (V-P), X (E-B), I (S-R), G (H-M).', ['V', 'P']),
        ('hauteur-i', 'I', 'Sur la ligne du milieu, quel point est à hauteur de S et de R ?', ['X', 'L', 'G', 'D', 'B'],
            'D (K-F), L (V-P), X (E-B), I (S-R), G (H-M).', ['S', 'R']),
      ];
      for (final (id, bonne, enonce, mauvaises, explication, reperes) in reprise) {
        questions.add(_figure(
          galop: galop,
          id: 'reprise-$id',
          enonce: enonce,
          bonne: bonne,
          mauvaises: mauvaises,
          explication: explication,
          schema: FigureCarriere(lettresMasquees: [bonne], lettresSurlignees: reperes),
          difficulte: 2,
          statut: statut,
        ));
      }
    }
    return questions;
  }

  // ---------------------------------------------------------------------
  // Figures à dessiner
  // ---------------------------------------------------------------------

  static Question _dessin(Galop galop, String id, FigureReprise figure, String explication, int difficulte, StatutContenu statut) {
    final q = Question.dessin(
      id: 'auto-g${galop.niveau}-dessin-$id',
      galopId: galop.id,
      figure: figure,
      explication: explication,
      difficulte: difficulte,
      statut: statut,
    );
    q.valider();
    return q;
  }

  static List<Question> _dessins(Galop galop, StatutContenu statut) {
    final n = galop.niveau;
    final questions = <Question>[];
    String nom(Main m) => m.name;

    for (final (depart, arrivee) in [('K', 'M'), ('M', 'K'), ('F', 'H'), ('H', 'F')]) {
      questions.add(_dessin(
        galop,
        'diagonale-${depart.toLowerCase()}',
        LigneLettres([depart, 'X', arrivee], 'Dessine le changement de main par la grande diagonale, de $depart à $arrivee.'),
        'La grande diagonale part du coin $depart, passe par X, le centre, et reprend la piste en $arrivee.',
        1,
        statut,
      ));
    }
    for (final (a, b) in [('V', 'P'), ('E', 'B'), ('S', 'R'), ('P', 'V'), ('B', 'E'), ('R', 'S')]) {
      questions.add(_dessin(
        galop,
        'doubler-${a.toLowerCase()}',
        LigneLettres([a, b], 'Dessine « doubler dans la largeur » de $a à $b.'),
        'Doubler dans la largeur : traverser en ligne droite entre deux lettres qui se font face, de $a à $b.',
        1,
        statut,
      ));
    }
    if (n <= 3) {
      questions.add(_dessin(
        galop,
        'ligne-milieu',
        const LigneLettres(['A', 'D', 'L', 'X', 'I', 'G', 'C'], 'Dessine la ligne du milieu, de A à C.'),
        'La ligne du milieu relie A à C en passant par D, L, X, I et G.',
        1,
        statut,
      ));
    }

    if (n >= 2) {
      for (final lettre in ['A', 'C']) {
        for (final main in Main.values) {
          questions.add(_dessin(
            galop,
            'cercle-${lettre.toLowerCase()}-${nom(main)}',
            Cercle(lettre: lettre, diametre: 20, main: main),
            'Le cercle de 20 m touche les deux grands côtés. À main ${nom(main)}, l’intérieur du cercle est à ${nom(main)} du cavalier.',
            2,
            statut,
          ));
        }
      }
      // Sur la ligne du milieu, la lettre est SUR le cercle : en X, la volte
      // fait au plus 10 m (elle touche alors la piste).
      for (final main in Main.values) {
        questions.add(_dessin(
          galop,
          'volte-x-${nom(main)}',
          Cercle(lettre: 'X', diametre: 10, main: main),
          'En X, la volte part de X et y revient ; avec 10 m de diamètre, elle touche la piste du côté de la main ${nom(main)}.',
          2,
          statut,
        ));
      }
      final diametresVolte = n >= 4 ? [10.0, 8.0, 6.0] : (n == 3 ? [10.0, 8.0] : [10.0]);
      for (final lettre in ['E', 'B', 'V', 'P', 'S', 'R']) {
        for (final d in diametresVolte) {
          final main = (lettre.codeUnitAt(0) + d.round()).isEven ? Main.gauche : Main.droite;
          questions.add(_dessin(
            galop,
            'volte-${lettre.toLowerCase()}-${d.round()}',
            Cercle(lettre: lettre, diametre: d, main: main),
            'La volte de ${d.round()} m part de $lettre vers l’intérieur et revient en $lettre, à main ${nom(main)}.',
            2,
            statut,
          ));
          questions.add(_dessin(
            galop,
            'demi-volte-${lettre.toLowerCase()}-${d.round()}',
            DemiVolte(lettre: lettre, diametre: d, main: main),
            'Demi-volte : un demi-cercle de ${d.round()} m vers l’intérieur, puis une oblique qui ramène sur la piste à l’autre main.',
            2,
            statut,
          ));
        }
      }
    }

    if (n >= 3) {
      final boucles = n >= 6 ? [3, 4, 5] : (n >= 4 ? [3, 4] : [3]);
      for (final b in boucles) {
        for (final depuisA in [true, false]) {
          for (final main in Main.values) {
            questions.add(_dessin(
              galop,
              'serpentine-$b-${depuisA ? 'a' : 'c'}-${nom(main)}',
              Serpentine(boucles: b, depuisA: depuisA, main: main),
              'Une serpentine de $b boucles va d’un petit côté à l’autre ; chaque boucle touche un grand côté, et l’on change de main à chaque passage sur la ligne du milieu.',
              3,
              statut,
            ));
          }
        }
      }
    }

    if (n >= 4) {
      for (final lettre in ['E', 'B', 'S', 'P']) {
        final main = lettre == 'E' || lettre == 'S' ? Main.gauche : Main.droite;
        questions.add(_dessin(
          galop,
          'demi-volte-renversee-${lettre.toLowerCase()}',
          DemiVolte(lettre: lettre, diametre: 10, main: main, renversee: true),
          'Demi-volte renversée : on quitte la piste en oblique, puis un demi-cercle ramène sur la piste à l’autre main.',
          3,
          statut,
        ));
      }
    }
    return questions;
  }
}
