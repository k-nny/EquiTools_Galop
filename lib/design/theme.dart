import 'package:flutter/material.dart';

import 'palette.dart';

/// Thème EquiTools : boutons en pilule, titres en graisse 800, champs
/// arrondis à 14, bordure or au focus. Même principe que Dressage.
ThemeData construireTheme() {
  final schema = ColorScheme.fromSeed(seedColor: Palette.charbon).copyWith(
    primary: Palette.charbon,
    onPrimary: Palette.ivoire,
    secondary: Palette.or,
    onSecondary: Palette.charbon,
    surface: Palette.ivoire,
    onSurface: Palette.charbon,
    error: Palette.faux,
  );
  final bordureChamp = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Palette.traitFin),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: Palette.ivoire,
    dividerColor: Palette.traitFin,
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.ivoire,
      foregroundColor: Palette.charbon,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: Palette.charbon,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontWeight: FontWeight.w800, color: Palette.charbon),
      headlineSmall: TextStyle(fontWeight: FontWeight.w800, color: Palette.charbon),
      titleLarge: TextStyle(fontWeight: FontWeight.w800, color: Palette.charbon),
      titleMedium: TextStyle(fontWeight: FontWeight.w700, color: Palette.charbon),
      bodyLarge: TextStyle(fontSize: 18, height: 1.4, color: Palette.charbon),
      bodyMedium: TextStyle(fontSize: 16, height: 1.4, color: Palette.charbon),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.charbon,
        foregroundColor: Palette.ivoire,
        disabledBackgroundColor: Palette.traitFin,
        shape: const StadiumBorder(),
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.charbon,
        shape: const StadiumBorder(),
        side: const BorderSide(color: Palette.charbon),
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    chipTheme: const ChipThemeData(
      selectedColor: Palette.orClair,
      backgroundColor: Palette.ivoire,
      side: BorderSide(color: Palette.traitFin),
      shape: StadiumBorder(),
      labelStyle: TextStyle(fontWeight: FontWeight.w700, color: Palette.charbon),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Palette.or,
      linearTrackColor: Palette.traitFin,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: bordureChamp,
      enabledBorder: bordureChamp,
      focusedBorder: bordureChamp.copyWith(
        borderSide: const BorderSide(color: Palette.or, width: 2),
      ),
    ),
  );
}
