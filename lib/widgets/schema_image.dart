import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/palette.dart';
import '../domain/question.dart';

/// Proportions (largeur / hauteur) de chaque schéma, d'après
/// assets/schemas/schemas.json (généré avec les images).
final proportionsSchemasProvider = FutureProvider<Map<String, double>>((ref) async {
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/schemas/schemas.json')) as Map<String, dynamic>;
    return {
      for (final e in json.entries)
        e.key: ((e.value as Map)['largeur'] as num).toDouble() / ((e.value as Map)['hauteur'] as num).toDouble(),
    };
  } catch (_) {
    return const {};
  }
});

/// Crédits des photos sous licence libre (assets/photos/credits.json) :
/// nom → « Photo : auteur, licence ».
final creditsPhotosProvider = FutureProvider<Map<String, String>>((ref) async {
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/photos/credits.json')) as Map<String, dynamic>;
    return {
      for (final e in json.entries)
        // Une image modifiée (légendes traduites, recadrage…) le dit, comme
        // le demandent les licences Creative Commons.
        e.key: 'Image : ${(e.value as Map)['auteur']}, ${(e.value as Map)['licence']} (Wikimedia Commons)'
            '${(e.value as Map)['retouche'] is String ? ', ${(e.value as Map)['retouche']}' : ''}',
    };
  } catch (_) {
    return const {};
  }
});

/// Proportions d'une photo, lues dans les crédits.
final proportionsPhotosProvider = FutureProvider<Map<String, double>>((ref) async {
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/photos/credits.json')) as Map<String, dynamic>;
    return {
      for (final e in json.entries)
        e.key: ((e.value as Map)['largeur'] as num).toDouble() / ((e.value as Map)['hauteur'] as num).toDouble(),
    };
  } catch (_) {
    return const {};
  }
});

/// Un nom commençant par « photo- » désigne une photo (assets/photos/*.jpg),
/// sinon un schéma dessiné (assets/schemas/*.png).
bool estPhoto(String nom) => nom.startsWith('photo-');
String cheminImage(String nom) => estPhoto(nom) ? 'assets/photos/$nom.jpg' : 'assets/schemas/$nom.png';

/// Un schéma de l'app, sur fond clair (même en mode sombre : c'est une
/// « feuille »), qui s'agrandit d'un toucher. [repere] : point marqué « ? »
/// (de 0 à 1). [surToucher] remplace l'agrandissement (questions de zone).
class SchemaImage extends ConsumerWidget {
  const SchemaImage({
    super.key,
    required this.schema,
    this.legende,
    this.repere,
    this.surToucher,
    this.calque,
    this.agrandissable = true,
  });

  final String schema;
  final String? legende;
  final ({double x, double y})? repere;

  /// Toucher en coordonnées de 0 à 1, et proportions de l'image (h / l).
  final void Function(double x, double y, double rapport)? surToucher;

  /// Dessin par-dessus l'image (zones corrigées, point touché).
  final CustomPainter? calque;
  final bool agrandissable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = estPhoto(schema);
    // Variables séparées : « a ? b?[c] : d » se lirait comme une liste.
    final Map<String, double>? proportionsConnues =
        photo ? ref.watch(proportionsPhotosProvider).valueOrNull : ref.watch(proportionsSchemasProvider).valueOrNull;
    final proportions = proportionsConnues?[schema] ?? 4 / 3;
    final Map<String, String>? credits = photo ? ref.watch(creditsPhotosProvider).valueOrNull : null;
    final credit = credits?[schema];
    final image = AspectRatio(
      aspectRatio: proportions,
      child: LayoutBuilder(
        builder: (context, contraintes) {
          final taille = Size(contraintes.maxWidth, contraintes.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: surToucher == null
                ? null
                : (d) => surToucher!(
                      (d.localPosition.dx / taille.width).clamp(0, 1).toDouble(),
                      (d.localPosition.dy / taille.height).clamp(0, 1).toDouble(),
                      taille.height / taille.width,
                    ),
            onTap: surToucher == null && agrandissable ? () => _agrandir(context) : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  cheminImage(schema),
                  fit: BoxFit.fill,
                  semanticLabel: legende ??
                      (surToucher != null
                          ? 'Schéma à toucher. Avec un lecteur d’écran, les réponses sont dans les actions du schéma.'
                          : repere != null
                              ? 'Schéma avec une partie marquée d’un point d’interrogation'
                              : photo
                                  ? 'Photo'
                                  : 'Schéma'),
                  errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_not_supported_outlined)),
                ),
                if (repere != null) CustomPaint(painter: _Repere(repere!)),
                if (calque != null) CustomPaint(painter: calque),
              ],
            ),
          );
        },
      ),
    );
    // Jamais plus haute que la moitié de l'écran (420 px au plus) : la
    // question et ses réponses restent visibles sans faire défiler.
    final hauteurMax = (MediaQuery.sizeOf(context).height * 0.5).clamp(220.0, 420.0).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: hauteurMax),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.ivoire,
                  border: Border.all(color: Palette.traitFin),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: image,
              ),
            ),
          ),
        ),
        if (legende != null && legende!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            legende!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
        if (credit != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(credit, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 10)),
          ),
        if (surToucher == null && agrandissable)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              photo ? 'Touche la photo pour l’agrandir.' : 'Touche le schéma pour l’agrandir.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
      ],
    );
  }

  void _agrandir(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Palette.ivoire,
          appBar: AppBar(
            backgroundColor: Palette.ivoire,
            foregroundColor: Palette.charbon,
            title: Text(legende ?? 'Schéma'),
          ),
          body: InteractiveViewer(
            maxScale: 5,
            child: Center(child: Image.asset(cheminImage(schema))),
          ),
        ),
      ),
    );
  }
}

/// Le point à nommer : rond doré avec « ? ».
class _Repere extends CustomPainter {
  _Repere(this.point);

  final ({double x, double y}) point;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(point.x * size.width, point.y * size.height);
    // Taille fixe à l'écran : assez grand pour être vu, sans cacher la partie.
    final rayon = (size.shortestSide * 0.035).clamp(11.0, 16.0).toDouble();
    canvas.drawCircle(centre, rayon + 3, Paint()..color = Palette.ivoire);
    canvas.drawCircle(centre, rayon, Paint()..color = Palette.charbon);
    final texte = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(color: Palette.orClair, fontSize: rayon * 1.3, fontWeight: FontWeight.w800),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    texte.paint(canvas, centre - Offset(texte.width / 2, texte.height / 2));
  }

  @override
  bool shouldRepaint(covariant _Repere ancien) => ancien.point != point;
}

/// Correction d'une question de zone : la bonne partie en vert (toute la
/// partie, avec ses limites, quand elle est délimitée), la partie touchée
/// par erreur en rouge, et le point touché.
class CalqueZone extends CustomPainter {
  CalqueZone({required this.bonne, this.touchee, this.touche, required this.juste});

  final ZoneSchema bonne;

  /// Partie touchée par erreur (null si juste ou si aucune partie touchée).
  final ZoneSchema? touchee;
  final Offset? touche;
  final bool juste;

  static void _dessinerZone(Canvas canvas, Size size, ZoneSchema zone, Color couleur, {double remplissage = 0.28}) {
    final fond = Paint()..color = couleur.withValues(alpha: remplissage);
    final trait = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    if (zone.estPartie) {
      for (final poly in zone.polygones) {
        final chemin = Path()..moveTo(poly.first.x * size.width, poly.first.y * size.height);
        for (final p in poly.skip(1)) {
          chemin.lineTo(p.x * size.width, p.y * size.height);
        }
        chemin.close();
        canvas.drawPath(chemin, fond);
        canvas.drawPath(chemin, trait);
      }
      return;
    }
    final centre = Offset(zone.x * size.width, zone.y * size.height);
    final rayon = zone.rayon * size.width;
    canvas.drawCircle(centre, rayon, fond);
    canvas.drawCircle(centre, rayon, trait);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final erreur = touchee;
    if (erreur != null) _dessinerZone(canvas, size, erreur, Palette.faux, remplissage: 0.18);
    _dessinerZone(canvas, size, bonne, Palette.juste);
    final t = touche;
    if (t != null) {
      final p = Offset(t.dx * size.width, t.dy * size.height);
      canvas.drawCircle(p, 9, Paint()..color = Palette.ivoire);
      canvas.drawCircle(p, 7, Paint()..color = juste ? Palette.juste : Palette.faux);
    }
  }

  @override
  bool shouldRepaint(covariant CalqueZone ancien) =>
      ancien.touche != touche || ancien.juste != juste || ancien.bonne != bonne || ancien.touchee != touchee;
}
