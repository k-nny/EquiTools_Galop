import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/palette.dart';
import '../../domain/bloc_fiche.dart';
import '../../domain/contenu_galop.dart';
import '../../domain/fiche.dart';
import '../../domain/offre.dart';
import '../../domain/quota.dart';
import '../../state/providers.dart';

class FichesEcran extends ConsumerWidget {
  const FichesEcran({super.key, required this.contenu});

  final ContenuGalop contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offre = ref.watch(offreProvider);
    final fiches = contenu.fichesVisibles(inclureBrouillons: inclureBrouillons);

    return Scaffold(
      appBar: AppBar(title: Text('Fiches · ${contenu.galop.libelle}')),
      body: fiches.isEmpty
          ? const Center(child: Text('Pas encore de fiche pour ce Galop.'))
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: fiches.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 20, endIndent: 20),
              itemBuilder: (context, i) {
                final fiche = fiches[i];
                final accessible = Quota.ficheAccessible(offre, fiche);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  title: Text(fiche.titre, style: Theme.of(context).textTheme.titleMedium),
                  subtitle: Text(fiche.domaine.libelle),
                  trailing: accessible
                      ? const Icon(Icons.chevron_right)
                      : const Icon(Icons.lock_outline, color: Palette.orFonce),
                  onTap: () {
                    if (accessible) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => FicheEcran(fiche: fiche)),
                      );
                    } else {
                      final niveau = NiveauOffre.niveauPourFiche(fiche.rang);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Cette fiche est disponible à partir du niveau ${niveau.libelle}.')),
                      );
                    }
                  },
                );
              },
            ),
    );
  }
}

class FicheEcran extends StatelessWidget {
  const FicheEcran({super.key, required this.fiche});

  final Fiche fiche;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final blocs = decouperFiche(fiche.contenu);

    return Scaffold(
      appBar: AppBar(title: Text(fiche.titre)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // Lisible aussi sur tablette et ordinateur.
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  fiche.domaine.libelle.toUpperCase(),
                  style: textes.labelMedium?.copyWith(color: Palette.orFonce, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                for (final bloc in blocs) ...[
                  _Bloc(bloc: bloc),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Texte avec les passages `**…**` en gras.
class _TexteRiche extends StatelessWidget {
  const _TexteRiche(this.texte, {this.style});

  final String texte;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyLarge;
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          for (final s in segmentsGras(texte))
            TextSpan(text: s.texte, style: s.gras ? const TextStyle(fontWeight: FontWeight.w700) : null),
        ],
      ),
    );
  }
}

class _Puce extends StatelessWidget {
  const _Puce(this.texte, {this.couleur = Palette.or});

  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('•  ', style: style?.copyWith(color: couleur)),
          Expanded(child: _TexteRiche(texte, style: style)),
        ],
      ),
    );
  }
}

/// Étape numérotée d'une procédure.
class _Etape extends StatelessWidget {
  const _Etape({required this.numero, required this.texte});

  final int numero;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(right: 10, top: 1),
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Palette.orPale, shape: BoxShape.circle),
            child: Text(
              '$numero',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Palette.orFonce,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(child: _TexteRiche(texte, style: style)),
        ],
      ),
    );
  }
}

class _Bloc extends StatelessWidget {
  const _Bloc({required this.bloc});

  final BlocFiche bloc;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    switch (bloc.type) {
      case TypeBloc.intertitre:
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            header: true,
            child: Text(bloc.texte, style: textes.titleLarge),
          ),
        );
      case TypeBloc.paragraphe:
        return _TexteRiche(bloc.texte);
      case TypeBloc.liste:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final ligne in bloc.lignes) _Puce(ligne)],
        );
      case TypeBloc.etapes:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < bloc.lignes.length; i++) _Etape(numero: i + 1, texte: bloc.lignes[i]),
          ],
        );
      case TypeBloc.retenir:
        return _Encadre(
          titre: 'À retenir',
          icone: Icons.lightbulb_outline,
          couleur: Palette.orFonce,
          fond: Palette.orPale,
          lignes: bloc.lignes,
        );
      case TypeBloc.securite:
        return _Encadre(
          titre: 'Sécurité',
          icone: Icons.warning_amber_rounded,
          couleur: Palette.faux,
          fond: const Color(0xFFFDECEA),
          lignes: bloc.lignes,
        );
    }
  }
}

/// Encadré « À retenir » ou « Sécurité ».
class _Encadre extends StatelessWidget {
  const _Encadre({
    required this.titre,
    required this.icone,
    required this.couleur,
    required this.fond,
    required this.lignes,
  });

  final String titre;
  final IconData icone;
  final Color couleur;
  final Color fond;
  final List<String> lignes;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        color: fond,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: couleur, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, size: 20, color: couleur),
              const SizedBox(width: 8),
              Text(titre, style: textes.titleSmall?.copyWith(color: couleur, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          for (final ligne in lignes)
            if (ligne.startsWith('- '))
              _Puce(ligne.substring(2), couleur: couleur)
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _TexteRiche(ligne),
              ),
        ],
      ),
    );
  }
}
