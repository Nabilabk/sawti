import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../features/settings/settings_provider.dart';

/// Gros bouton de l'espace enfant : 64 px minimum, coins arrondis.
/// Les couleurs viennent du thème (contraste et mode sombre inclus).
class BigButton extends ConsumerWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Taille minimale d'un bouton, en pixels.
  static const double minSize = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final style = FilledButton.styleFrom(
      minimumSize: const Size(minSize, minSize),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      // Animations coupées : le bouton réagit instantanément.
      animationDuration: settings.duration(kThemeChangeDuration),
    );
    final text = Text(label, textAlign: TextAlign.center);

    if (icon == null) {
      return FilledButton(onPressed: onPressed, style: style, child: text);
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon),
      label: text,
    );
  }
}