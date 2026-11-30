import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'design/theme.dart';
import 'features/accueil/accueil_ecran.dart';

class EquiToolsGalopApp extends StatelessWidget {
  const EquiToolsGalopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EquiTools Galop',
      debugShowCheckedModeBanner: false,
      theme: construireTheme(),
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AccueilEcran(),
    );
  }
}
