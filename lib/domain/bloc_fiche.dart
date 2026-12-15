/// Découpage du texte d'une fiche en blocs à afficher.
///
/// Syntaxe, ligne par ligne (une ligne vide sépare les paragraphes) :
/// - `## Titre` : intertitre ;
/// - `- ` : élément de liste à puces ;
/// - `1. `, `2. `… : étape numérotée ;
/// - `> ` : ligne d'un encadré « À retenir » (`> - …` : puce dans l'encadré) ;
/// - `! ` : ligne d'un encadré « Sécurité » ;
/// - `[[schema:nom|légende]]` : schéma (assets/schemas/nom.png) ;
/// - `[[carriere:20x60|légende]]` : carrière et ses lettres ;
/// - sinon : texte d'un paragraphe.
/// Les lignes consécutives de même nature forment un seul bloc.
/// Dans le texte, `**mot**` est affiché en gras.
library;

enum TypeBloc { intertitre, paragraphe, liste, etapes, retenir, securite, schema, carriere }

class BlocFiche {
  const BlocFiche(this.type, this.lignes);

  final TypeBloc type;

  /// Lignes du bloc, préfixe (`## `, `- `, `> `, `! `) retiré. Dans un
  /// encadré, une ligne qui commence encore par `- ` est un élément de liste.
  final List<String> lignes;

  String get texte => lignes.join('\n');
}

/// Morceau de texte, en gras ou non.
class Segment {
  const Segment(this.texte, {this.gras = false});

  final String texte;
  final bool gras;
}

List<BlocFiche> decouperFiche(String contenu) {
  final blocs = <BlocFiche>[];
  for (final brut in contenu.split(RegExp(r'\n\s*\n'))) {
    final lignes = brut
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    // Dans un même bloc, les lignes consécutives de même nature forment un
    // bloc : un paragraphe suivi d'une liste sans ligne vide reste lisible.
    TypeBloc? type;
    var courant = <String>[];
    void fermer() {
      if (type == null || courant.isEmpty) return;
      blocs.add(type == TypeBloc.paragraphe
          ? BlocFiche(TypeBloc.paragraphe, [courant.join('\n')])
          : BlocFiche(type!, courant));
      courant = <String>[];
    }

    for (final ligne in lignes) {
      final image = _image.firstMatch(ligne);
      if (image != null) {
        fermer();
        type = null;
        // [[photo:robe-bai|…]] : photo assets/photos/photo-robe-bai.jpg,
        // affichée comme un schéma (avec son crédit).
        final sorte = image.group(1)!;
        final nom = image.group(2)!.trim();
        blocs.add(BlocFiche(
          sorte == 'carriere' ? TypeBloc.carriere : TypeBloc.schema,
          [sorte == 'photo' && !nom.startsWith('photo-') ? 'photo-$nom' : nom, (image.group(3) ?? '').trim()],
        ));
        continue;
      }
      if (ligne.startsWith('## ')) {
        fermer();
        type = null;
        blocs.add(BlocFiche(TypeBloc.intertitre, [ligne.substring(3).trim()]));
        continue;
      }
      final (nature, texte) = _nature(ligne);
      if (nature != type) {
        fermer();
        type = nature;
      }
      courant.add(texte);
    }
    fermer();
  }
  return blocs;
}

final _numero = RegExp(r'^\d+\.\s+');
final _image = RegExp(r'^\[\[(schema|carriere|photo):([^|\]]+)(?:\|([^\]]*))?\]\]$');

(TypeBloc, String) _nature(String ligne) {
  if (ligne.startsWith('- ')) return (TypeBloc.liste, ligne.substring(2).trim());
  if (ligne.startsWith('> ')) return (TypeBloc.retenir, ligne.substring(2).trim());
  if (ligne.startsWith('! ')) return (TypeBloc.securite, ligne.substring(2).trim());
  if (_numero.hasMatch(ligne)) return (TypeBloc.etapes, ligne.replaceFirst(_numero, ''));
  return (TypeBloc.paragraphe, ligne);
}

/// Découpe `texte` autour des `**…**`. Un `**` sans partenaire reste tel quel.
List<Segment> segmentsGras(String texte) {
  final segments = <Segment>[];
  var reste = texte;
  while (true) {
    final debut = reste.indexOf('**');
    final fin = debut < 0 ? -1 : reste.indexOf('**', debut + 2);
    if (debut < 0 || fin < 0) {
      if (reste.isNotEmpty) segments.add(Segment(reste));
      return segments;
    }
    if (debut > 0) segments.add(Segment(reste.substring(0, debut)));
    final gras = reste.substring(debut + 2, fin);
    if (gras.isNotEmpty) segments.add(Segment(gras, gras: true));
    reste = reste.substring(fin + 2);
  }
}

/// Texte sans les marques de gras (recherche, longueur, accessibilité).
String sansMarques(String texte) => segmentsGras(texte).map((s) => s.texte).join();

/// Texte d'une fiche à lire à voix haute : sans les images, avec des
/// pauses entre les blocs et la mention des encadrés.
String texteALire(String titre, String contenu) {
  final morceaux = <String>[titre];
  for (final b in decouperFiche(contenu)) {
    switch (b.type) {
      case TypeBloc.schema || TypeBloc.carriere:
        continue;
      case TypeBloc.retenir:
        morceaux.add('À retenir. ${sansMarques(b.lignes.join('. '))}');
      case TypeBloc.securite:
        morceaux.add('Sécurité. ${sansMarques(b.lignes.join('. '))}');
      default:
        morceaux.add(sansMarques(b.lignes.join('. ')));
    }
  }
  return morceaux.join('.\n').replaceAll(RegExp(r'\.\s*\.'), '.');
}
