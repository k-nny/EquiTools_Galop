import 'package:flutter/material.dart';

import '../design/palette.dart';
import '../domain/figures/comparaison.dart';
import '../domain/figures/figure_reprise.dart';
import '../domain/question.dart';
import 'carriere_schema.dart';

/// Carrière de 20 × 60 sur laquelle on dessine une figure au doigt.
/// Après validation, la figure attendue s'affiche en or par-dessus le tracé.
class DessinCarriere extends StatefulWidget {
  const DessinCarriere({
    super.key,
    required this.figure,
    required this.onValide,
    this.resultat,
    this.hauteur = 460,
  });

  final FigureReprise figure;

  /// Appelé à la validation, avec le résultat de la comparaison.
  final ValueChanged<ResultatDessin> onValide;

  /// Résultat déjà obtenu : le dessin est figé et la figure attendue affichée.
  final ResultatDessin? resultat;
  final double hauteur;

  @override
  State<DessinCarriere> createState() => _DessinCarriereState();
}

class _DessinCarriereState extends State<DessinCarriere> {
  static const taille = TailleCarriere.c20x60;
  final List<Offset> _trace = [];

  bool get _fige => widget.resultat != null;

  void _ajouter(Offset local, Size size) {
    final m = CarriereSchema.versMetres(local, size, taille);
    // On garde le doigt dans la carrière (avec 2 m de tolérance autour).
    final borne = Offset(m.dx.clamp(-2.0, 22.0).toDouble(), m.dy.clamp(-2.0, taille.longueur + 2).toDouble());
    setState(() => _trace.add(borne));
  }

  void _valider() {
    widget.onValide(comparerDessin(List.of(_trace), widget.figure.points(taille)));
  }

  @override
  Widget build(BuildContext context) {
    final schema = FigureCarriere(lettresSurlignees: widget.figure.reperes);
    final textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_fige)
          Text(
            'Dessine d’un seul trait, en partant de ${widget.figure.depart}.',
            style: textes.bodySmall,
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 8),
        Center(
          child: SizedBox(
            height: widget.hauteur,
            child: AspectRatio(
              aspectRatio: CarriereSchema.ratio(taille),
              child: LayoutBuilder(
                builder: (context, contraintes) {
                  final size = Size(contraintes.maxWidth, contraintes.maxHeight);
                  // Listener (événements bruts) plutôt qu'un GestureDetector :
                  // le tracé ne doit pas entrer en concurrence avec le défilement.
                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _fige
                        ? null
                        : (e) {
                            setState(_trace.clear);
                            _ajouter(e.localPosition, size);
                          },
                    onPointerMove: _fige ? null : (e) => _ajouter(e.localPosition, size),
                    child: Semantics(
                      label: 'Carrière de 20 mètres sur 60 où dessiner la figure',
                      child: CustomPaint(
                        size: size,
                        painter: PeintreCarriere(
                          schema,
                          dessin: List.of(_trace),
                          cible: _fige ? widget.figure.points(taille) : const [],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_fige)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _trace.isEmpty ? null : () => setState(_trace.clear),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Effacer'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _trace.length < 2 ? null : _valider,
                  icon: const Icon(Icons.check),
                  label: const Text('Valider'),
                ),
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 18, height: 4, color: Palette.charbon),
              const SizedBox(width: 6),
              Text('ton tracé', style: textes.bodySmall),
              const SizedBox(width: 16),
              Container(width: 18, height: 4, color: Palette.or),
              const SizedBox(width: 6),
              Text('figure attendue', style: textes.bodySmall),
            ],
          ),
      ],
    );
  }
}
