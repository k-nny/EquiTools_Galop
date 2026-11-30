import 'package:equitools_galop/app.dart';
import 'package:equitools_galop/data/depot_local.dart';
import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Premier lancement : tranche d’âge puis accueil', (tester) async {
    final depot = DepotLocal(StockageMemoire());
    await tester.pumpWidget(ProviderScope(
      overrides: [depotLocalProvider.overrideWithValue(depot)],
      child: const EquiToolsGalopApp(),
    ));
    await tester.pump();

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
      ..modifier((d) => d.copyWith(trancheAge: TrancheAge.moinsDe15, galopVise: 2));
    await tester.pumpWidget(ProviderScope(
      overrides: [depotLocalProvider.overrideWithValue(depot)],
      child: const EquiToolsGalopApp(),
    ));
    await tester.pump();

    expect(find.text('Quel âge as-tu ?'), findsNothing);
    expect(find.text('Quel Galop prépares-tu ?'), findsOneWidget);
  });
}
