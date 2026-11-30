import 'package:flutter/material.dart';

import '../design/palette.dart';
import '../domain/question.dart';

/// Schéma provisoire d'une carrière 20 × 40, vue de dessus, entrée par A
/// en bas. Il sera remplacé par le moteur de figures d'EquiTools Dressage
/// (Carriere, classes de figures, animation) une fois extrait dans le
/// package partagé equitools_carriere.
class CarriereSchema extends StatelessWidget {
  const CarriereSchema({super.key, this.figure = const FigureCarriere(), this.hauteur = 300});

  final FigureCarriere figure;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Schéma de carrière 20 mètres sur 40',
      child: Center(
        child: SizedBox(
          height: hauteur,
          child: AspectRatio(
            aspectRatio: 0.62,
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

  /// Positions en mètres : x de 0 (gauche) à 20, y de 0 (C, en haut) à 40
  /// (A, en bas). Pour un cavalier entrant en A, K-E-H sont à gauche et
  /// F-B-M à droite ; K, F, H, M sont à 6 m des petits côtés.
  static const positions = <String, Offset>{
    'A': Offset(10, 40),
    'K': Offset(0, 34),
    'E': Offset(0, 20),
    'H': Offset(0, 6),
    'C': Offset(10, 0),
    'M': Offset(20, 6),
    'B': Offset(20, 20),
    'F': Offset(20, 34),
    'X': Offset(10, 20),
  };

  static const _marge = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    final zone = Rect.fromLTWH(
      _marge,
      _marge,
      size.width - 2 * _marge,
      size.height - 2 * _marge,
    );
    Offset versEcran(Offset metres) => Offset(
          zone.left + metres.dx / 20 * zone.width,
          zone.top + metres.dy / 40 * zone.height,
        );

    canvas.drawRect(zone, Paint()..color = Palette.orPale);
    canvas.drawRect(
      zone,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.charbon,
    );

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

    for (final entree in positions.entries) {
      final lettre = entree.key;
      final masquee = figure.lettresMasquees.contains(lettre);
      final surlignee = figure.lettresSurlignees.contains(lettre);
      // X n'est pas matérialisé en carrière : on ne l'affiche que s'il sert.
      if (lettre == 'X' && !masquee && !surlignee && !trace.contains('X')) continue;

      final surLaPiste = versEcran(entree.value);
      final position = lettre == 'X' ? surLaPiste : _aLExterieur(surLaPiste, entree.value);
      if (masquee || surlignee) {
        canvas.drawCircle(
          position,
          14,
          Paint()..color = masquee ? Palette.or : Palette.orClair,
        );
      }
      final texte = TextPainter(
        text: TextSpan(
          text: masquee ? '?' : lettre,
          style: const TextStyle(
            color: Palette.charbon,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      texte.paint(canvas, position - Offset(texte.width / 2, texte.height / 2));
      texte.dispose();
    }
  }

  Offset _aLExterieur(Offset ecran, Offset metres) {
    const ecart = _marge / 2;
    if (metres.dy == 0) return ecran.translate(0, -ecart);
    if (metres.dy == 40) return ecran.translate(0, ecart);
    if (metres.dx == 0) return ecran.translate(-ecart, 0);
    return ecran.translate(ecart, 0);
  }

  @override
  bool shouldRepaint(_PeintreCarriere ancien) => ancien.figure != figure;
}
