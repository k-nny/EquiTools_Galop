import 'package:flutter/material.dart';

/// Palette EquiTools, reprise de la classe Palette d'EquiTools Dressage.
/// À déplacer dans le package partagé equitools_design.
/// Règle : l'or décore, le charbon porte le texte et les actions.
abstract final class Palette {
  static const charbon = Color(0xFF1D2225);
  static const or = Color(0xFFB38328);
  static const orFonce = Color(0xFF8F6A1D);
  static const orClair = Color(0xFFD9B780);
  static const orPale = Color(0xFFF3EAD6);
  static const ivoire = Color(0xFFFBF8F2);
  static const traitFin = Color(0xFFE7DFCE);

  /// Propres au quiz : toujours doublées d'une icône ✓ / ✗.
  static const juste = Color(0xFF2E7D32);
  static const faux = Color(0xFFC62828);
}
