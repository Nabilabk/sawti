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

  /// Police ronde de l'espace enfant (français et arabe).
  static const String childFont = 'BalooBhaijaan2';

  /// Police « facile à lire » (réglage du parent) : lettres bien
  /// distinctes (I, l, 1 ; b, d…), pensée pour les lecteurs fragiles.
  /// Elle n'a pas de lettres arabes : l'arabe est alors écrit avec
  /// [childFont] (police de secours).
  static const String readableFont = 'AtkinsonHyperlegible';

  static final RoundedRectangleBorder _roundedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
  );

  static ThemeData get light => _light(childFont);

  static ThemeData _light(String font) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      onPrimary: Colors.white,
      surface: background,
      onSurface: text,
    );

    final textTheme = _textTheme(font);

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
      fontFamily: font,
      fontFamilyFallback: const [childFont],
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
  static ThemeData get highContrast => _highContrast(childFont);

  static ThemeData _highContrast(String font) {
    final base = _light(font);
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

  /// Thème sombre doux, pour le soir : fond bleu nuit, couleurs atténuées.
  static ThemeData get dark => _darkSoft(childFont);

  static ThemeData _darkSoft(String font) => _dark(
    font: font,
    background: const Color(0xFF1B2440),
    card: const Color(0xFF253157),
    foreground: const Color(0xFFE4E9F2),
    primary: const Color(0xFF8FAFD3),
    onPrimary: const Color(0xFF101828),
  );

  /// Thème sombre à contraste élevé : fond noir, texte blanc.
  static ThemeData get darkHighContrast => _darkContrast(childFont);

  static ThemeData _darkContrast(String font) => _dark(
    font: font,
    background: Colors.black,
    card: const Color(0xFF1A1A1A),
    foreground: Colors.white,
    primary: const Color(0xFF9CC8F0),
    onPrimary: Colors.black,
  );

  /// Choisit le thème selon les réglages sensoriels, coloré avec la couleur
  /// préférée de l'enfant ([accent]). Avec le contraste élevé, la couleur
  /// n'est pas appliquée : on garde le bleu foncé, plus lisible.
  /// [policeFacile] : police facile à lire ([readableFont]) partout.
  static ThemeData forSettings({
    required bool sombre,
    required bool contraste,
    Color? accent,
    bool policeFacile = false,
  }) {
    final font = policeFacile ? readableFont : childFont;
    final ThemeData theme;
    if (sombre) {
      theme = contraste ? _darkContrast(font) : _darkSoft(font);
    } else {
      theme = contraste ? _highContrast(font) : _light(font);
    }
    if (accent == null || contraste) return theme;
    return withAccent(theme, accent);
  }

  /// [base] coloré avec la couleur de l'enfant ([accent]) : tout le schéma
  /// de couleurs (boutons, conteneurs, contours…) est généré à partir
  /// d'elle (ColorScheme.fromSeed), en gardant le fond et le texte du
  /// thème. Le soir (thème sombre), la même couleur est un peu éclaircie
  /// pour rester lisible sur le fond bleu nuit.
  static ThemeData withAccent(ThemeData base, Color accent) {
    final dark = base.brightness == Brightness.dark;
    final hsl = HSLColor.fromColor(accent);
    final primary = dark
        ? hsl.withLightness(hsl.lightness.clamp(0.65, 0.80)).toColor()
        : accent;
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: base.brightness,
      primary: primary,
      onPrimary: _readableOn(primary),
      surface: base.colorScheme.surface,
      onSurface: base.colorScheme.onSurface,
    );
    return base.copyWith(
      colorScheme: scheme,
      appBarTheme: base.appBarTheme.copyWith(
        // En-tête teinté de la couleur préférée, sans être criard.
        backgroundColor: Color.alphaBlend(
          primary.withValues(alpha: 0.25),
          base.scaffoldBackgroundColor,
        ),
      ),
    );
  }

  /// Blanc ou texte foncé : celui qui contraste le mieux avec [color].
  static Color _readableOn(Color color) {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    return ratio(color, Colors.white) >= ratio(color, text)
        ? Colors.white
        : text;
  }

  static ThemeData _dark({
    required String font,
    required Color background,
    required Color card,
    required Color foreground,
    required Color primary,
    required Color onPrimary,
  }) {
    final base = _light(font);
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

  /// Toutes les tailles de texte sont à 22 minimum. [font] : la police
  /// ronde de l'enfant, ou la police facile à lire ; l'arabe retombe
  /// toujours sur [childFont].
  static TextTheme _textTheme(String font) {
    TextStyle style(double size, [FontWeight weight = FontWeight.w400]) =>
        TextStyle(
          fontFamily: font,
          fontFamilyFallback: const [childFont],
          fontSize: size,
          fontWeight: weight,
          color: text,
        );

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
