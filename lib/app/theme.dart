import 'package:flutter/material.dart';

/// Thème global de l'application : calme, contrasté et lisible.
class AppTheme {
  AppTheme._();

  /// Fond crème.
  static const Color background = Color(0xFFF7F3EA);

  /// Couleur principale : bleu doux.
  static const Color primary = Color(0xFF7FA7C9);

  /// Texte foncé, bien lisible sur le fond crème.
  static const Color text = Color(0xFF2E3A46);

  /// Taille de police minimale utilisée partout dans l'app.
  static const double minFontSize = 22;

  /// Rayon des coins arrondis (boutons, cartes).
  static const double radius = 24;

  static final RoundedRectangleBorder _roundedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
  );

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      onPrimary: Colors.white,
      surface: background,
      onSurface: text,
    );
    
  
  

    final textTheme = _textTheme();

    final buttonStyle = ButtonStyle(
      shape: WidgetStatePropertyAll(_roundedShape),
      minimumSize: const WidgetStatePropertyAll(Size(64, 56)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      ),
      textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 2,
        margin: EdgeInsets.zero,
        shape: _roundedShape,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: buttonStyle),
      filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(_roundedShape)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: text,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: _roundedShape,
      ),
    );
  }
    /// Thème à contraste élevé : fond blanc, texte noir.
  static ThemeData get highContrast {
    final base = light;
    final textTheme = base.textTheme.apply(
      bodyColor: Colors.black,
      displayColor: Colors.black,
    );

    return base.copyWith(
      scaffoldBackgroundColor: Colors.white,
      colorScheme: base.colorScheme.copyWith(
        primary: const Color(0xFF1F4E79),
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: Colors.black,
      ),
      textTheme: textTheme,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        titleTextStyle: textTheme.titleLarge,
      ),
    );
  }
    /// Thème sombre : fond gris foncé doux, texte clair.
  static ThemeData get dark => _dark(
        background: const Color(0xFF1E2329),
        card: const Color(0xFF2A313A),
        foreground: const Color(0xFFE8ECEF),
        primary: primary,
        onPrimary: const Color(0xFF10151A),
      );

  /// Thème sombre à contraste élevé : fond noir, texte blanc.
  static ThemeData get darkHighContrast => _dark(
        background: Colors.black,
        card: const Color(0xFF1A1A1A),
        foreground: Colors.white,
        primary: const Color(0xFF9CC8F0),
        onPrimary: Colors.black,
      );

  /// Choisit le thème selon les réglages sensoriels.
  static ThemeData forSettings({
    required bool sombre,
    required bool contraste,
  }) {
    if (sombre) return contraste ? darkHighContrast : dark;
    return contraste ? highContrast : light;
  }

  static ThemeData _dark({
    required Color background,
    required Color card,
    required Color foreground,
    required Color primary,
    required Color onPrimary,
  }) {
    final base = light;
    final textTheme = base.textTheme.apply(
      bodyColor: foreground,
      displayColor: foreground,
    );

    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
        primary: primary,
        onPrimary: onPrimary,
        surface: background,
        onSurface: foreground,
      ),
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: background,
        foregroundColor: foreground,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: base.cardTheme.copyWith(color: card),
      snackBarTheme: base.snackBarTheme.copyWith(backgroundColor: card),
    );
  }

  /// Toutes les tailles de texte sont à 22 minimum.
  static TextTheme _textTheme() {
    TextStyle style(double size, [FontWeight weight = FontWeight.w400]) =>
        TextStyle(fontSize: size, fontWeight: weight, color: text);

    return TextTheme(
      displayLarge: style(48),
      displayMedium: style(42),
      displaySmall: style(36),
      headlineLarge: style(34, FontWeight.w600),
      headlineMedium: style(30, FontWeight.w600),
      headlineSmall: style(28, FontWeight.w600),
      titleLarge: style(26, FontWeight.w600),
      titleMedium: style(24, FontWeight.w500),
      titleSmall: style(minFontSize, FontWeight.w500),
      bodyLarge: style(24),
      bodyMedium: style(minFontSize),
      bodySmall: style(minFontSize),
      labelLarge: style(minFontSize, FontWeight.w600),
      labelMedium: style(minFontSize, FontWeight.w500),
      labelSmall: style(minFontSize, FontWeight.w500),
    );
  }
}
