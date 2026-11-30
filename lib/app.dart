import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design/theme.dart';
import 'features/accueil/accueil_ecran.dart';
import 'features/bienvenue/bienvenue_ecran.dart';
import 'state/providers.dart';

class EquiToolsGalopApp extends ConsumerWidget {
  const EquiToolsGalopApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final premierLancement = ref.watch(trancheAgeProvider) == null;
    return MaterialApp(
      title: 'EquiTools Galop',
      debugShowCheckedModeBanner: false,
      theme: construireTheme(),
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: premierLancement ? const BienvenueEcran() : const AccueilEcran(),
    );
  }
}
