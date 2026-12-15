import 'dart:math';

import 'question.dart';

/// Nombre de réponses proposées pour un QCM.
const choixParQuestion = 4;

/// Indices des réponses à afficher, dans l'ordre d'affichage.
///
/// Une question de QCM peut avoir une réserve de mauvaises réponses plus
/// grande que ce qui est affiché : à chaque tirage, on garde la bonne
/// réponse et on pioche les autres au hasard. Une même question ne se
/// présente donc presque jamais deux fois à l'identique.
List<int> choixAffiches(Question question, Random random, {int maximum = choixParQuestion}) {
  final tous = List<int>.generate(question.choix.length, (i) => i);
  switch (question.type) {
    case TypeQuestion.vraiFaux:
      return tous; // Vrai puis Faux, toujours dans cet ordre.
    case TypeQuestion.ordre:
      tous.shuffle(random);
      // Ne jamais proposer d'emblée le bon ordre.
      for (var essais = 0; essais < 10 && tous.length > 1 && question.estCorrecte(tous); essais++) {
        tous.shuffle(random);
      }
      return tous;
    case TypeQuestion.dessin:
    case TypeQuestion.zone:
      return const []; // pas de réponses à choisir : on dessine ou on touche.
    case TypeQuestion.qcm:
    case TypeQuestion.figure:
      final bonnes = question.bonneReponse.toSet();
      final mauvaises = [for (final i in tous) if (!bonnes.contains(i)) i]..shuffle(random);
      final retenues = [...bonnes, ...mauvaises.take(maximum - bonnes.length)]..shuffle(random);
      return retenues;
  }
}
