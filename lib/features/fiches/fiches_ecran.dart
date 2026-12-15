import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../domain/bloc_fiche.dart';
import '../../domain/contenu_galop.dart';
import '../../domain/fiche.dart';
import '../../domain/offre.dart';
import '../../domain/question.dart';
import '../../domain/quota.dart';
import '../../services/lecture.dart';
import '../../state/providers.dart';
import '../../widgets/carriere_schema.dart';
import '../../widgets/schema_image.dart';
import '../recherche/recherche_ecran.dart';

enum _Filtre { toutes, nonLues, favoris }

class FichesEcran extends ConsumerStatefulWidget {
  const FichesEcran({super.key, required this.contenu});

  final ContenuGalop contenu;

  @override
  ConsumerState<FichesEcran> createState() => _FichesEcranState();
}

class _FichesEcranState extends ConsumerState<FichesEcran> {
  _Filtre _filtre = _Filtre.toutes;

  @override
  Widget build(BuildContext context) {
    final offre = ref.watch(offreProvider);
    final suivi = ref.watch(suiviProvider);
    final toutes = widget.contenu.fichesVisibles(inclureBrouillons: inclureBrouillons);
    final fiches = [
      for (final f in toutes)
        if (switch (_filtre) {
          _Filtre.toutes => true,
          _Filtre.nonLues => !suivi.fichesLues.contains(f.id),
          _Filtre.favoris => suivi.favoris.contains(f.id),
        })
          f,
    ];
    final lues = toutes.where((f) => suivi.fichesLues.contains(f.id)).length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Fiches · ${widget.contenu.galop.libelle}'),
        actions: [
          IconButton(
            tooltip: 'Rechercher dans les fiches',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RechercheEcran()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$lues fiche${lues > 1 ? 's' : ''} lue${lues > 1 ? 's' : ''} sur ${toutes.length}',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(minHeight: 6, value: toutes.isEmpty ? 0 : lues / toutes.length),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (filtre, libelle) in const [
                      (_Filtre.toutes, 'Toutes'),
                      (_Filtre.nonLues, 'À lire'),
                      (_Filtre.favoris, 'Favoris'),
                    ])
                      ChoiceChip(
                        label: Text(libelle),
                        selected: _filtre == filtre,
                        onSelected: (_) => setState(() => _filtre = filtre),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: fiches.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        switch (_filtre) {
                          _Filtre.favoris => 'Pas encore de favori. Touche l’étoile d’une fiche pour la retrouver ici.',
                          _Filtre.nonLues => 'Tu as lu toutes les fiches de ce Galop. Bravo !',
                          _Filtre.toutes => 'Pas encore de fiche pour ce Galop.',
                        },
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: fiches.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, indent: 20, endIndent: 20),
                    itemBuilder: (context, i) => TuileFiche(fiche: fiches[i], offre: offre),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Une fiche dans une liste : titre, domaine, lue, favori, cadenas.
class TuileFiche extends ConsumerWidget {
  const TuileFiche({super.key, required this.fiche, required this.offre, this.sousTitre});

  final Fiche fiche;
  final NiveauOffre offre;
  final String? sousTitre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suivi = ref.watch(suiviProvider);
    final accessible = Quota.ficheAccessible(offre, fiche);
    final lue = suivi.fichesLues.contains(fiche.id);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Icon(
        lue ? Icons.check_circle : Icons.circle_outlined,
        color: lue ? context.teintes.juste : context.teintes.trait,
        semanticLabel: lue ? 'Lue' : 'À lire',
      ),
      title: Text(fiche.titre, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(sousTitre ?? fiche.domaine.libelle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (suivi.favoris.contains(fiche.id)) Icon(Icons.star, color: context.teintes.accent, semanticLabel: 'Favori'),
          accessible ? const Icon(Icons.chevron_right) : Icon(Icons.lock_outline, color: context.teintes.accent),
        ],
      ),
      onTap: () => ouvrirFiche(context, ref, fiche),
    );
  }
}

/// Ouvre une fiche si l'offre le permet ; sinon, explique quelle offre
/// l'ouvre.
void ouvrirFiche(BuildContext context, WidgetRef ref, Fiche fiche) {
  if (Quota.ficheAccessible(ref.read(offreProvider), fiche)) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FicheEcran(fiche: fiche)));
    return;
  }
  final niveau = NiveauOffre.niveauPourFiche(fiche.rang);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('La fiche « ${fiche.titre} » est disponible à partir du niveau ${niveau.libelle}.')),
  );
}

class FicheEcran extends ConsumerStatefulWidget {
  const FicheEcran({super.key, required this.fiche});

  final Fiche fiche;

  @override
  ConsumerState<FicheEcran> createState() => _FicheEcranState();
}

class _FicheEcranState extends ConsumerState<FicheEcran> {
  @override
  void initState() {
    super.initState();
    // Ouvrir une fiche la marque comme lue (après le premier affichage).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(suiviProvider.notifier).lire(widget.fiche.id);
    });
  }

  @override
  void dispose() {
    ServiceLecture.instance.arreter();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fiche = widget.fiche;
    final textes = Theme.of(context).textTheme;
    final blocs = decouperFiche(fiche.contenu);
    final favori = ref.watch(suiviProvider).favoris.contains(fiche.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(fiche.titre),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: ServiceLecture.instance.enCours,
            builder: (_, lecture, __) => IconButton(
              tooltip: lecture ? 'Arrêter la lecture' : 'Écouter la fiche',
              icon: Icon(lecture ? Icons.stop_circle_outlined : Icons.volume_up_outlined),
              onPressed: () => lecture
                  ? ServiceLecture.instance.arreter()
                  : ServiceLecture.instance.lire(texteALire(fiche.titre, fiche.contenu)),
            ),
          ),
          IconButton(
            tooltip: favori ? 'Retirer des favoris' : 'Ajouter aux favoris',
            icon: Icon(favori ? Icons.star : Icons.star_border, color: favori ? context.teintes.accent : null),
            onPressed: () => ref.read(suiviProvider.notifier).basculerFavori(fiche.id),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // Lisible aussi sur tablette et ordinateur.
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  '${fiche.domaine.libelle.toUpperCase()} · GALOP ${fiche.galopId.split('-').last}',
                  style: textes.labelMedium?.copyWith(color: context.teintes.accent, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                for (final bloc in blocs) ...[
                  _Bloc(bloc: bloc),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    ref.read(suiviProvider.notifier).marquerNonLue(fiche.id);
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.undo),
                  label: const Text('Marquer comme à relire'),
                ),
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
            decoration: BoxDecoration(color: context.teintes.carte, shape: BoxShape.circle),
            child: Text(
              '$numero',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: context.teintes.accent,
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
      case TypeBloc.schema:
        return SchemaImage(schema: bloc.lignes[0], legende: bloc.lignes[1]);
      case TypeBloc.carriere:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CarriereSchema(figure: FigureCarriere(taille: TailleCarriere.depuisCode(bloc.lignes[0]))),
            if (bloc.lignes[1].isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(bloc.lignes[1], textAlign: TextAlign.center, style: textes.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
            ],
          ],
        );
      case TypeBloc.retenir:
        return _Encadre(
          titre: 'À retenir',
          icone: Icons.lightbulb_outline,
          couleur: context.teintes.accent,
          fond: context.teintes.carte,
          lignes: bloc.lignes,
        );
      case TypeBloc.securite:
        return _Encadre(
          titre: 'Sécurité',
          icone: Icons.warning_amber_rounded,
          couleur: context.teintes.faux,
          fond: context.teintes.fondSecurite,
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
