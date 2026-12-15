import 'package:equitools_galop/app.dart';
import 'package:equitools_galop/data/depot_local.dart';
import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Premier lancement : présentation, tranche d’âge puis accueil', (tester) async {
    final depot = DepotLocal(StockageMemoire());
    await tester.pumpWidget(ProviderScope(
      overrides: [depotLocalProvider.overrideWithValue(depot)],
      child: const EquiToolsGalopApp(),
    ));
    await tester.pump();

    // Présentation en trois pages : « Suivant » deux fois, puis « C’est parti ».
    expect(find.text('Des quiz qui changent chaque semaine'), findsOneWidget);
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();
    expect(depot.donnees.accueilVu, isTrue);

    expect(find.text('Quel âge as-tu ?'), findsOneWidget);
    await tester.tap(find.text('15 ans ou plus'));
    await tester.pump();

    expect(depot.donnees.trancheAge, TrancheAge.quinzeEtPlus);
    expect(find.text('Quel Galop prépares-tu ?'), findsOneWidget);
    for (var niveau = 1; niveau <= 7; niveau++) {
      expect(find.text('Galop $niveau'), findsWidgets);
    }
  });

  testWidgets('Lancements suivants : directement l’accueil', (tester) async {
    final depot = DepotLocal(StockageMemoire())
      ..modifier((d) => d.copyWith(trancheAge: TrancheAge.moinsDe15, galopVise: 2, accueilVu: true));
    await tester.pumpWidget(ProviderScope(
      overrides: [depotLocalProvider.overrideWithValue(depot)],
      child: const EquiToolsGalopApp(),
    ));
    await tester.pump();

    expect(find.text('Quel âge as-tu ?'), findsNothing);
    expect(find.text('Quel Galop prépares-tu ?'), findsOneWidget);
  });

  testWidgets('« Passer » la présentation mène à l’écran d’âge', (tester) async {
    final depot = DepotLocal(StockageMemoire());
    await tester.pumpWidget(ProviderScope(
      overrides: [depotLocalProvider.overrideWithValue(depot)],
      child: const EquiToolsGalopApp(),
    ));
    await tester.pump();
    await tester.tap(find.text('Passer'));
    await tester.pumpAndSettle();
    expect(find.text('Quel âge as-tu ?'), findsOneWidget);
  });
}
