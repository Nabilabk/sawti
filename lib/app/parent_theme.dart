import 'package:flutter/material.dart';

import 'theme.dart';

/// Couleurs de l'espace parent : la palette de l'app (crème, bleu doux,
/// ardoise), plus des teintes douces pour les icônes et les états.
class ParentColors {
  ParentColors._();

  /// Fond crème de l'app.
  static const Color background = AppTheme.background;
  static const Color surface = Colors.white;

  /// Bordures et séparateurs, chauds pour aller avec le crème.
  static const Color border = Color(0xFFE8E1D3);
  static const Color divider = Color(0xFFF0EBE0);
  static const Color buttonBorder = Color(0xFFDDD5C6);

  /// Textes : ardoise de l'app, puis deux gris lisibles (≥ 4,5:1).
  static const Color text = AppTheme.text;
  static const Color textMuted = Color(0xFF5B6875);
  static const Color textSubtle = Color(0xFF6B7682);

  /// Bleu doux de l'app : remplissages (anneau, barres, sélection).
  static const Color accent = AppTheme.primary;

  /// Même bleu, plus foncé : textes, liens et bouton principal (le bleu
  /// doux est trop clair pour du texte).
  static const Color ink = Color(0xFF3E6F96);
  static const Color accentSoft = Color(0xFFE6EEF5);
  static const Color navIndicator = Color(0xFFE1EBF4);
  static const Color barMuted = Color(0xFFC9D9E7);
  static const Color pictoBackground = Color(0xFFF4EFE6);

  static const Color star = Color(0xFFF2A93B);
  static const Color amber = Color(0xFF9A5B00);
  static const Color amberSoft = Color(0xFFFFF4E0);
  static const Color green = Color(0xFF0B6B4B);
  static const Color greenSoft = Color(0xFFE7F5EE);
  static const Color purple = Color(0xFF4B3FB3);
  static const Color purpleSoft = Color(0xFFEFEDFB);
  static const Color error = Color(0xFFB42318);
}

/// Thème de l'espace parent (et thérapeute) : textes de taille adulte,
/// bordures fines au lieu des ombres, polices Inter et Plus Jakarta Sans.
/// L'espace enfant garde [AppTheme.light].
class ParentTheme {
  ParentTheme._();

  static const String bodyFont = 'Inter';
  static const String displayFont = 'PlusJakartaSans';

  /// Rayon des cartes.
  static const double radius = 18;

  static TextStyle display(double size, {Color? color}) => TextStyle(
    fontFamily: displayFont,
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.15,
    color: color ?? ParentColors.text,
  );

  static TextStyle body(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
  }) => TextStyle(
    fontFamily: bodyFont,
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color ?? ParentColors.text,
  );

  static final ThemeData light = _build();

  static ThemeData _build() {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: ParentColors.ink,
          surface: ParentColors.surface,
        ).copyWith(
          primary: ParentColors.ink,
          onPrimary: Colors.white,
          primaryContainer: ParentColors.accentSoft,
          onPrimaryContainer: ParentColors.ink,
          secondary: ParentColors.accent,
          onSecondary: ParentColors.text,
          secondaryContainer: ParentColors.navIndicator,
          onSecondaryContainer: ParentColors.ink,
          surface: ParentColors.surface,
          onSurface: ParentColors.text,
          onSurfaceVariant: ParentColors.textMuted,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Colors.white,
          surfaceContainerHigh: Colors.white,
          surfaceContainerHighest: ParentColors.pictoBackground,
          outline: ParentColors.buttonBorder,
          outlineVariant: ParentColors.divider,
          error: ParentColors.error,
          surfaceTint: Colors.transparent,
        );

    final textTheme = TextTheme(
      displaySmall: display(32),
      headlineLarge: display(28),
      headlineMedium: display(26),
      headlineSmall: display(22),
      titleLarge: body(18, weight: FontWeight.w600),
      titleMedium: body(16, weight: FontWeight.w600),
      titleSmall: body(14, weight: FontWeight.w600),
      bodyLarge: body(16),
      bodyMedium: body(14.5, height: 1.4),
      bodySmall: body(13, color: ParentColors.textMuted),
      labelLarge: body(14, weight: FontWeight.w600),
      labelMedium: body(12.5, weight: FontWeight.w600),
      labelSmall: body(12, weight: FontWeight.w500),
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: const BorderSide(color: ParentColors.border),
    );
    const buttonSize = Size(0, 48);

    return ThemeData(
      useMaterial3: true,
      fontFamily: bodyFont,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: ParentColors.background,
      dividerTheme: const DividerThemeData(
        color: ParentColors.divider,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ParentColors.background,
        foregroundColor: ParentColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: display(20),
      ),
      cardTheme: CardThemeData(
        color: ParentColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ParentColors.ink,
          foregroundColor: Colors.white,
          minimumSize: buttonSize,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF3A4753),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          side: const BorderSide(color: ParentColors.buttonBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ParentColors.ink,
          minimumSize: const Size(0, 44),
          textStyle: textTheme.labelLarge,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: ParentColors.ink,
        foregroundColor: Colors.white,
        elevation: 1,
        shape: StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ParentColors.buttonBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ParentColors.buttonBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ParentColors.ink, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ParentColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: ParentColors.navIndicator,
        elevation: 0,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? body(12, weight: FontWeight.w700, color: ParentColors.ink)
              : body(
                  12,
                  weight: FontWeight.w500,
                  color: ParentColors.textMuted,
                ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? ParentColors.ink
                : ParentColors.textMuted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: ParentColors.surface,
        indicatorColor: ParentColors.navIndicator,
        selectedIconTheme: const IconThemeData(color: ParentColors.ink),
        unselectedIconTheme: const IconThemeData(color: ParentColors.textMuted),
        selectedLabelTextStyle: body(
          12,
          weight: FontWeight.w700,
          color: ParentColors.ink,
        ),
        unselectedLabelTextStyle: body(
          12,
          weight: FontWeight.w500,
          color: ParentColors.textMuted,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ParentColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: display(20),
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ParentColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: ParentColors.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ParentColors.border),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: ParentColors.textMuted,
        titleTextStyle: body(15, weight: FontWeight.w600),
        subtitleTextStyle: body(13, color: ParentColors.textMuted),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ParentColors.text,
        contentTextStyle: body(14, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: ParentColors.text,
        // Texte blanc sur la puce choisie (fond foncé), foncé sinon. La
        // couleur dépend de l'état (et non tout le style : la puce perdait
        // alors la couleur, et le texte des puces non choisies devenait
        // blanc sur blanc).
        labelStyle: body(13, weight: FontWeight.w600).copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Colors.white
                : ParentColors.text,
          ),
        ),
        secondaryLabelStyle: body(
          13,
          weight: FontWeight.w600,
          color: Colors.white,
        ),
        side: const BorderSide(color: ParentColors.buttonBorder),
        shape: const StadiumBorder(),
        showCheckmark: false,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ParentColors.ink,
      ),
    );
  }
}

/// Une carte blanche à bordure fine, comme dans la maquette.
class ParentCard extends StatelessWidget {
  const ParentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Petite pastille arrondie : icône + texte (rappel, synchronisation...).
class ParentChip extends StatelessWidget {
  const ParentChip({
    super.key,
    required this.label,
    this.icon,
    this.background = ParentColors.accentSoft,
    this.foreground = ParentColors.ink,
  });

  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ParentTheme.body(
                12.5,
                weight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icône dans un carré arrondi coloré (actions rapides, activités).
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.background = ParentColors.accentSoft,
    this.foreground = ParentColors.ink,
    this.size = 40,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size * 0.5, color: foreground),
    );
  }
}

/// Titre de section (« Actions rapides », « Activité récente »...), avec
/// un lien facultatif à droite.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(action!),
          ),
      ],
    );
  }
}

/// Petit intitulé en majuscules (« AUJOURD'HUI », « MATIN »...).
class Overline extends StatelessWidget {
  const Overline(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: ParentTheme.body(
        12,
        weight: FontWeight.w600,
        color: ParentColors.textMuted,
      ).copyWith(letterSpacing: 0.7),
    );
  }
}
