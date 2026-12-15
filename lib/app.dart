import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/donnees_locales.dart';
import 'design/theme.dart';
import 'features/accueil/accueil_ecran.dart';
import 'features/bienvenue/bienvenue_ecran.dart';
import 'features/compte/retours_ecran.dart';
import 'features/presentation/presentation_ecran.dart';
import 'state/providers.dart';

class EquiToolsGalopApp extends ConsumerStatefulWidget {
  const EquiToolsGalopApp({super.key});

  @override
  ConsumerState<EquiToolsGalopApp> createState() => _EquiToolsGalopAppState();
}

class _EquiToolsGalopAppState extends ConsumerState<EquiToolsGalopApp> {
  final _messager = GlobalKey<ScaffoldMessengerState>();

  @override
  Widget build(BuildContext context) {
    final premierLancement = ref.watch(trancheAgeProvider) == null;
    final presentationVue = ref.watch(suiviProvider.select((s) => s.accueilVu));
    final reglages = ref.watch(reglagesProvider);
    return MaterialApp(
      title: 'EquiTools Galop',
      debugShowCheckedModeBanner: false,
      theme: construireTheme(),
      darkTheme: construireTheme(sombre: true),
      themeMode: switch (reglages.theme) {
        ThemeChoisi.systeme => ThemeMode.system,
        ThemeChoisi.clair => ThemeMode.light,
        ThemeChoisi.sombre => ThemeMode.dark,
      },
      // Taille du texte choisie dans les réglages, en plus de celle du
      // téléphone.
      builder: (context, enfant) {
        final media = MediaQuery.of(context);
        final echelle = media.textScaler.scale(1) * reglages.tailleTexte;
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(echelle.clamp(0.8, 2.2).toDouble())),
          child: enfant ?? const SizedBox.shrink(),
        );
      },
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scaffoldMessengerKey: _messager,
      home: Retours(
        messager: _messager,
        child: !presentationVue
            ? const PresentationEcran()
            : premierLancement
                ? const BienvenueEcran()
                : const AccueilEcran(),
      ),
    );
  }
}
