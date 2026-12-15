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
  const CarriereSchema({
    super.key,
    this.figure = const FigureCarriere(),
    this.hauteur = 440,
    this.dessin = const [],
    this.cible = const [],
  });

  final FigureCarriere figure;
  final double hauteur;

  /// Tracé de l'utilisateur, en mètres (charbon).
  final List<Offset> dessin;

  /// Figure attendue, en mètres (or), affichée après la réponse.
  final List<Offset> cible;

  /// Rapport largeur / hauteur du schéma pour une taille de carrière.
  static double ratio(TailleCarriere taille) => (20 + 6) / (taille.longueur + 6);

  /// Zone de la piste dans un schéma de taille [size] (3 m de marge pour les lettres).
  static Rect zone(Size size) {
    final marge = size.width * 3 / 26;
    return Rect.fromLTWH(marge, marge, size.width - 2 * marge, size.height - 2 * marge);
  }

  /// Mètres → pixels.
  static Offset versEcran(Offset metres, Size size, TailleCarriere taille) {
    final z = zone(size);
    return Offset(z.left + metres.dx / 20 * z.width, z.top + metres.dy / taille.longueur * z.height);
  }

  /// Pixels → mètres (pour le dessin au doigt).
  static Offset versMetres(Offset ecran, Size size, TailleCarriere taille) {
    final z = zone(size);
    return Offset((ecran.dx - z.left) / z.width * 20, (ecran.dy - z.top) / z.height * taille.longueur);
  }

  @override
  Widget build(BuildContext context) {
    final taille = figure.taille;
    // Largeur 20 m + lettres de chaque côté, longueur + lettres en haut et en bas.
    final ratio = CarriereSchema.ratio(taille);
    return Semantics(
      label: 'Schéma de carrière ${taille.code.replaceAll('x', ' mètres sur ')} mètres',
      child: Center(
        child: SizedBox(
          height: hauteur,
          child: AspectRatio(
            aspectRatio: ratio,
            child: CustomPaint(painter: PeintreCarriere(figure, dessin: dessin, cible: cible)),
          ),
        ),
      ),
    );
  }
}

/// Dessine la carrière, ses lettres, et éventuellement un tracé utilisateur
/// et la figure attendue (en mètres).
class PeintreCarriere extends CustomPainter {
  PeintreCarriere(this.figure, {this.dessin = const [], this.cible = const []});

  final FigureCarriere figure;
  final List<Offset> dessin;
  final List<Offset> cible;

  @override
  void paint(Canvas canvas, Size size) {
    final positions = figure.taille.positions;
    final longueur = figure.taille.longueur;
    final marge = size.width * 3 / 26; // 3 m de marge pour les lettres
    final zone = CarriereSchema.zone(size);
    Offset versEcran(({double x, double y}) m) =>
        CarriereSchema.versEcran(Offset(m.x, m.y), size, figure.taille);

    // Fond clair sous tout le schéma : les lettres, écrites en charbon autour
    // de la piste, restent lisibles en mode sombre.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = Palette.ivoire,
    );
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

    _tracer(canvas, size, cible, Palette.or, 5);
    _tracer(canvas, size, dessin, Palette.charbon, 3);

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

  void _tracer(Canvas canvas, Size size, List<Offset> metres, Color couleur, double epaisseur) {
    if (metres.length < 2) return;
    final chemin = Path();
    for (var i = 0; i < metres.length; i++) {
      final p = CarriereSchema.versEcran(metres[i], size, figure.taille);
      if (i == 0) {
        chemin.moveTo(p.dx, p.dy);
      } else {
        chemin.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      chemin,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = epaisseur
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = couleur,
    );
    // Point de départ, pour voir le sens.
    canvas.drawCircle(CarriereSchema.versEcran(metres.first, size, figure.taille), epaisseur + 2, Paint()..color = couleur);
  }

  @override
  bool shouldRepaint(PeintreCarriere ancien) =>
      ancien.figure != figure || ancien.dessin != dessin || ancien.cible != cible;
}
