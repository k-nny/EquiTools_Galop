import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../comptes/config.dart';
import '../cartes/cartes_ecran.dart';
import '../lexique/lexique_ecran.dart';
import '../recherche/recherche_ecran.dart';
import '../reglages/reglages_ecran.dart';

/// Pages d'information du site (dossier web/, générées par
/// outils/pages/generer_pages.py), comme dans EquiTools Dressage :
/// (fichier, titre).
const List<(String, String)> pagesInfo = [
  ('guide.html', "Guide d'utilisation"),
  ('galops.html', 'Les Galops 1 à 7'),
  ('lettres-carriere.html', 'Les lettres de la carrière'),
  ('figures.html', 'Les figures de manège'),
  ('lexique.html', 'Lexique équestre'),
  ('a-propos.html', 'À propos'),
  ('confidentialite.html', 'Confidentialité'),
  ('mentions-legales.html', 'Mentions légales'),
  ('conditions-de-vente.html', 'Conditions de vente'),
  ('contact.html', 'Contact'),
];

/// Ouvre une page d'information dans le navigateur (nouvel onglet sur le web).
Future<void> ouvrirPageInfo(String fichier) async {
  final base = urlSite;
  if (base == null) return;
  await launchUrl(base.resolve('/$fichier'), mode: LaunchMode.externalApplication);
}

/// Menu « ⋮ » de la barre du haut : les pages d'information.
class MenuInfos extends StatelessWidget {
  const MenuInfos({super.key});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Informations',
        icon: const Icon(Icons.more_vert),
        onSelected: (valeur) {
          final Widget? ecran = switch (valeur) {
            '#affichage' => const ReglagesEcran(),
            '#lexique' => const LexiqueEcran(),
            '#cartes' => const CartesEcran(),
            '#recherche' => const RechercheEcran(),
            _ => null,
          };
          if (ecran == null) {
            ouvrirPageInfo(valeur);
          } else {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem<String>(value: '#affichage', child: Text('Réglages (affichage, rappel, sauvegarde)')),
          const PopupMenuItem<String>(value: '#lexique', child: Text('Lexique équestre')),
          const PopupMenuItem<String>(value: '#cartes', child: Text('Cartes de révision')),
          const PopupMenuItem<String>(value: '#recherche', child: Text('Rechercher dans les fiches')),
          const PopupMenuDivider(),
          for (final (fichier, titre) in pagesInfo) PopupMenuItem<String>(value: fichier, child: Text(titre)),
        ],
      );
}

/// Lien texte vers une page d'information (conditions de vente, etc.).
class LienInfo extends StatelessWidget {
  const LienInfo(this.fichier, this.texte, {super.key});

  final String fichier;
  final String texte;

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
        onPressed: () => ouvrirPageInfo(fichier),
        child: Text(texte, style: const TextStyle(decoration: TextDecoration.underline)),
      );
}
