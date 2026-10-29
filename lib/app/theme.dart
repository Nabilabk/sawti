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
