import 'package:flutter/material.dart';

import 'palette.dart';

/// Couleurs de surface propres à l'app, claires ou sombres selon le thème.
/// Les écrans les lisent avec `context.teintes` plutôt que d'utiliser
/// directement [Palette], pour que le mode sombre s'applique partout.
@immutable
class Teintes extends ThemeExtension<Teintes> {
  const Teintes({
    required this.carte,
    required this.surface,
    required this.trait,
    required this.texte,
    required this.accent,
    required this.fondSecurite,
    required this.juste,
    required this.faux,
    required this.bordure,
  });

  /// Encadré doré (panneau du Galop, correction, « À retenir »).
  final Color carte;

  /// Bouton de réponse, carte blanche.
  final Color surface;

  /// Bordures fines.
  final Color trait;

  /// Texte principal.
  final Color texte;

  /// Or lisible sur le fond (titres d'encadrés, icônes).
  final Color accent;

  /// Fond de l'encadré « Sécurité ».
  final Color fondSecurite;

  /// Bonne et mauvaise réponse : contraste d'au moins 4,5:1 sur les fonds
  /// du thème (toujours doublées d'une icône ✓ / ✗).
  final Color juste;
  final Color faux;

  /// Bord des éléments à toucher (réponses) : contraste d'au moins 3:1.
  final Color bordure;

  static const clair = Teintes(
    carte: Palette.orPale,
    surface: Colors.white,
    trait: Palette.traitFin,
    texte: Palette.charbon,
    // Un peu plus foncé que orFonce : 5:1 sur l'encadré doré.
    accent: Color(0xFF7D5C17),
    fondSecurite: Color(0xFFFDECEA),
    juste: Palette.juste,
    faux: Palette.faux,
    bordure: Color(0xFF8C8170),
  );

  static const sombre = Teintes(
    carte: Color(0xFF2E2A22),
    surface: Color(0xFF262C30),
    trait: Color(0xFF3A4247),
    texte: Color(0xFFEDE8DE),
    accent: Palette.orClair,
    fondSecurite: Color(0xFF3A2526),
    juste: Color(0xFF81C784),
    faux: Color(0xFFEF9A9A),
    bordure: Color(0xFF6B767C),
  );

  @override
  Teintes copyWith({
    Color? carte,
    Color? surface,
    Color? trait,
    Color? texte,
    Color? accent,
    Color? fondSecurite,
    Color? juste,
    Color? faux,
    Color? bordure,
  }) =>
      Teintes(
        carte: carte ?? this.carte,
        surface: surface ?? this.surface,
        trait: trait ?? this.trait,
        texte: texte ?? this.texte,
        accent: accent ?? this.accent,
        fondSecurite: fondSecurite ?? this.fondSecurite,
        juste: juste ?? this.juste,
        faux: faux ?? this.faux,
        bordure: bordure ?? this.bordure,
      );

  @override
  Teintes lerp(ThemeExtension<Teintes>? other, double t) {
    if (other is! Teintes) return this;
    return Teintes(
      carte: Color.lerp(carte, other.carte, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      trait: Color.lerp(trait, other.trait, t)!,
      texte: Color.lerp(texte, other.texte, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      fondSecurite: Color.lerp(fondSecurite, other.fondSecurite, t)!,
      juste: Color.lerp(juste, other.juste, t)!,
      faux: Color.lerp(faux, other.faux, t)!,
      bordure: Color.lerp(bordure, other.bordure, t)!,
    );
  }
}

extension TeintesDuContexte on BuildContext {
  Teintes get teintes => Theme.of(this).extension<Teintes>() ?? Teintes.clair;
}

/// Thème EquiTools : boutons en pilule, titres en graisse 800, champs
/// arrondis à 14, bordure or au focus. Même principe que Dressage.
/// [sombre] : fond charbon, texte ivoire, or plus clair.
ThemeData construireTheme({bool sombre = false}) {
  final teintes = sombre ? Teintes.sombre : Teintes.clair;
  final fond = sombre ? const Color(0xFF181C1E) : Palette.ivoire;
  final texte = teintes.texte;
  final principal = sombre ? Palette.orClair : Palette.charbon;
  final surPrincipal = sombre ? Palette.charbon : Palette.ivoire;
  final schema = ColorScheme.fromSeed(
    seedColor: Palette.charbon,
    brightness: sombre ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: principal,
    onPrimary: surPrincipal,
    secondary: Palette.or,
    onSecondary: Palette.charbon,
    surface: fond,
    onSurface: texte,
    error: sombre ? const Color(0xFFEF9A9A) : Palette.faux,
  );
  final bordureChamp = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: teintes.trait),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: sombre ? Brightness.dark : Brightness.light,
    colorScheme: schema,
    scaffoldBackgroundColor: fond,
    dividerColor: teintes.trait,
    extensions: [teintes],
    appBarTheme: AppBarTheme(
      backgroundColor: fond,
      foregroundColor: texte,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TextStyle(color: texte, fontSize: 20, fontWeight: FontWeight.w800),
    ),
    textTheme: TextTheme(
      headlineMedium: TextStyle(fontWeight: FontWeight.w800, color: texte),
      headlineSmall: TextStyle(fontWeight: FontWeight.w800, color: texte),
      titleLarge: TextStyle(fontWeight: FontWeight.w800, color: texte),
      titleMedium: TextStyle(fontWeight: FontWeight.w700, color: texte),
      bodyLarge: TextStyle(fontSize: 18, height: 1.4, color: texte),
      bodyMedium: TextStyle(fontSize: 16, height: 1.4, color: texte),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: principal,
        foregroundColor: surPrincipal,
        disabledBackgroundColor: teintes.trait,
        shape: const StadiumBorder(),
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: texte,
        shape: const StadiumBorder(),
        side: BorderSide(color: texte),
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    chipTheme: ChipThemeData(
      selectedColor: sombre ? Palette.orFonce : Palette.orClair,
      backgroundColor: fond,
      side: BorderSide(color: teintes.trait),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(fontWeight: FontWeight.w700, color: texte),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Palette.or,
      linearTrackColor: teintes.trait,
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
