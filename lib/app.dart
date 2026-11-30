import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design/theme.dart';
import 'features/accueil/accueil_ecran.dart';
import 'features/bienvenue/bienvenue_ecran.dart';
import 'features/compte/retours_ecran.dart';
import 'state/providers.dart';

class EquiToolsGalopApp extends ConsumerStatefulWidget {
  const EquiToolsGalopApp({super.key});

  @override
  ConsumerState<EquiToolsGalopApp> createState() => _EquiToolsGalopAppState();
}

class _EquiToolsGalopAppState extends ConsumerState<EquiToolsGalopApp> {
  final _messager = GlobalKey<ScaffoldMessengerState>();
  final _navigateur = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final premierLancement = ref.watch(trancheAgeProvider) == null;
    return MaterialApp(
      title: 'EquiTools Galop',
      debugShowCheckedModeBanner: false,
      theme: construireTheme(),
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scaffoldMessengerKey: _messager,
      navigatorKey: _navigateur,
      home: Retours(
        messager: _messager,
        navigateur: _navigateur,
        child: premierLancement ? const BienvenueEcran() : const AccueilEcran(),
      ),
    );
  }
}
