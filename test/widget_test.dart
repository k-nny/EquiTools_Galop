import 'package:equitools_galop/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('L’accueil affiche le titre et les sept Galops', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: EquiToolsGalopApp()));
    await tester.pump();

    expect(find.text('EquiTools Galop'), findsOneWidget);
    expect(find.text('Quel Galop prépares-tu ?'), findsOneWidget);
    for (var niveau = 1; niveau <= 7; niveau++) {
      expect(find.text('Galop $niveau'), findsWidgets);
    }
  });
}
