import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/theme.dart';
import '../../state/providers.dart';

/// Présentation de l'app au tout premier lancement : trois pages, que l'on
/// peut passer. Elle n'est plus montrée ensuite.
class PresentationEcran extends ConsumerStatefulWidget {
  const PresentationEcran({super.key});

  @override
  ConsumerState<PresentationEcran> createState() => _PresentationEcranState();
}

class _PresentationEcranState extends ConsumerState<PresentationEcran> {
  final _pages = PageController();
  int _page = 0;

  static const _contenu = [
    (
      Icons.quiz_outlined,
      'Des quiz qui changent chaque semaine',
      'Pour chaque Galop, du 1 au 7 : choix multiples, vrai ou faux, étapes à remettre dans l’ordre, '
          'parties du cheval à toucher, figures à dessiner sur la carrière. Chaque réponse est corrigée et expliquée.',
    ),
    (
      Icons.menu_book_outlined,
      'Des fiches pour tout comprendre',
      'Près de 150 fiches illustrées de schémas et de photos. Après une erreur, « Revoir la fiche » t’emmène '
          'directement à la bonne explication. Lexique, cartes de révision et recherche sont là aussi.',
    ),
    (
      Icons.flag_outlined,
      'Un objectif, un programme',
      'Indique la date de ton examen : l’app te propose un programme du jour, compte tes jours de révision '
          'et te prépare avec des examens blancs. Les Galops se passent au club : l’app t’aide à réviser la théorie.',
    ),
  ];

  void _terminer() => ref.read(suiviProvider.notifier).terminerAccueil();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final derniere = _page == _contenu.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _terminer, child: const Text('Passer')),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  for (final (icone, titre, texte) in _contenu)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(color: context.teintes.carte, shape: BoxShape.circle),
                            child: Icon(icone, size: 56, color: context.teintes.accent),
                          ),
                          const SizedBox(height: 28),
                          Text(titre, style: textes.headlineSmall, textAlign: TextAlign.center),
                          const SizedBox(height: 14),
                          Text(texte, style: textes.bodyLarge, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Semantics(
              label: 'Page ${_page + 1} sur ${_contenu.length}',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _contenu.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? context.teintes.accent : context.teintes.trait,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: derniere
                      ? _terminer
                      : () => _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                  child: Text(derniere ? 'C’est parti' : 'Suivant'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
