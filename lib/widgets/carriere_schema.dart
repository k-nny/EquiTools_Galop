import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design/palette.dart';
import '../domain/question.dart';

/// Schéma d'une carrière vue de dessus, entrée par A en bas : 20 × 60 par
/// défaut, avec toutes ses lettres (K V E S H à gauche, F P B R M à droite,
/// D L X I G sur la ligne du milieu, en plus clair car non marquées au sol).
/// À remplacer par le moteur de figures d'EquiTools Dressage
/// (package equitools_carriere) quand il sera extrait.
class CarriereSchema extends StatelessWidget {
  const CarriereSchema({super.key, this.figure = const FigureCarriere(), this.hauteur = 360});

  final FigureCarriere figure;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final taille = figure.taille;
    // Largeur 20 m + lettres de chaque côté, longueur + lettres en haut et en bas.
    final ratio = (20 + 6) / (taille.longueur + 6);
    return Semantics(
      label: 'Schéma de carrière ${taille.code.replaceAll('x', ' mètres sur ')} mètres',
      child: Center(
        child: SizedBox(
          height: hauteur,
          child: AspectRatio(
            aspectRatio: ratio,
            child: CustomPaint(painter: _PeintreCarriere(figure)),
          ),
        ),
      ),
    );
  }
}

class _PeintreCarriere extends CustomPainter {
  _PeintreCarriere(this.figure);

  final FigureCarriere figure;

  @override
  void paint(Canvas canvas, Size size) {
    final positions = figure.taille.positions;
    final longueur = figure.taille.longueur;
    final marge = size.width * 3 / 26; // 3 m de marge pour les lettres
    final zone = Rect.fromLTWH(marge, marge, size.width - 2 * marge, size.height - 2 * marge);
    Offset versEcran(({double x, double y}) m) =>
        Offset(zone.left + m.x / 20 * zone.width, zone.top + m.y / longueur * zone.height);

    canvas.drawRect(zone, Paint()..color = Palette.orPale);
    canvas.drawRect(
      zone,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.charbon,
    );

    // Ligne du milieu, en pointillés discrets.
    final milieuHaut = versEcran((x: 10.0, y: 0.0));
    final milieuBas = versEcran((x: 10.0, y: longueur));
    final pointilles = Paint()
      ..color = Palette.orClair
      ..strokeWidth = 1;
    for (var y = milieuHaut.dy; y < milieuBas.dy; y += 8) {
      canvas.drawLine(Offset(milieuHaut.dx, y), Offset(milieuHaut.dx, math.min(y + 4, milieuBas.dy)), pointilles);
    }

    final trace = figure.trace.where(positions.containsKey).toList();
    if (trace.length >= 2) {
      final chemin = Path();
      for (var i = 0; i < trace.length; i++) {
        final point = versEcran(positions[trace[i]]!);
        if (i == 0) {
          chemin.moveTo(point.dx, point.dy);
        } else {
          chemin.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        chemin,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Palette.charbon,
      );
      canvas.drawCircle(versEcran(positions[trace.first]!), 5, Paint()..color = Palette.charbon);
    }

    final taillePolice = math.max(11.0, math.min(17.0, marge * 0.55));
    for (final entree in positions.entries) {
      final lettre = entree.key;
      final masquee = figure.lettresMasquees.contains(lettre);
      final surlignee = figure.lettresSurlignees.contains(lettre);
      final auMilieu = TailleCarriere.lettresDuMilieu.contains(lettre);
      final surLaPiste = versEcran(entree.value);

      Offset position;
      if (auMilieu) {
        canvas.drawCircle(surLaPiste, 2.5, Paint()..color = Palette.orFonce);
        position = surLaPiste.translate(taillePolice * 0.9, 0);
      } else {
        position = _aLExterieur(surLaPiste, entree.value, longueur, marge / 2);
      }

      if (masquee || surlignee) {
        canvas.drawCircle(
          position,
          taillePolice * 0.85,
          Paint()..color = masquee ? Palette.or : Palette.orClair,
        );
      }
      final texte = TextPainter(
        text: TextSpan(
          text: masquee ? '?' : lettre,
          style: TextStyle(
            color: auMilieu && !masquee && !surlignee ? Palette.orFonce : Palette.charbon,
            fontWeight: auMilieu ? FontWeight.w600 : FontWeight.w800,
            fontSize: auMilieu ? taillePolice * 0.85 : taillePolice,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      texte.paint(canvas, position - Offset(texte.width / 2, texte.height / 2));
      texte.dispose();
    }
  }

  Offset _aLExterieur(Offset ecran, ({double x, double y}) metres, double longueur, double ecart) {
    if (metres.y == 0) return ecran.translate(0, -ecart);
    if (metres.y == longueur) return ecran.translate(0, ecart);
    if (metres.x == 0) return ecran.translate(-ecart, 0);
    return ecran.translate(ecart, 0);
  }

  @override
  bool shouldRepaint(_PeintreCarriere ancien) => ancien.figure != figure;
}
