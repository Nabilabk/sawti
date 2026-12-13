import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/scanning.dart';
import '../counting/train_widgets.dart';
import '../../core/widgets/picto_label.dart';

/// Fond des écrans au style de la gare des nombres (« Compter »).
Color trainBackground(BuildContext context) {
  final theme = Theme.of(context);
  return theme.brightness == Brightness.dark
      ? theme.scaffoldBackgroundColor
      : const Color(0xFFF6F3FC);
}

/// Une carte blanche arrondie à l'ombre violette, comme les gares.
BoxDecoration trainCard({Color color = Colors.white, double radius = 26}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: [
      BoxShadow(
        color: TrainColors.violet.withValues(alpha: 0.16),
        blurRadius: 14,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

/// Le bouton rond blanc des écrans « Compter ».
class TrainRoundButton extends StatelessWidget {
  const TrainRoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.filled = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return ScanTarget(
      onSelect: onPressed,
      radius: 999,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: filled ? TrainColors.violet : Colors.white,
          foregroundColor: filled ? Colors.white : TrainColors.ink,
          minimumSize: const Size(48, 48),
        ),
        icon: Icon(icon),
      ),
    );
  }
}

/// Un grand bouton violet arrondi (« Fini », « Lire »).
class TrainButton extends StatelessWidget {
  const TrainButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = true,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return ScanTarget(onSelect: onPressed, radius: 22, child: _button());
  }

  Widget _button() {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        backgroundColor: filled ? TrainColors.violet : Colors.white,
        foregroundColor: filled ? Colors.white : TrainColors.violetDark,
        disabledBackgroundColor: TrainColors.violetPale,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      icon: Icon(icon, size: 28),
      // Petit écran : le texte rétrécit, il n'est jamais coupé.
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

/// Une pastille à toucher (onglet) : violette quand elle est choisie.
class TrainPill extends StatelessWidget {
  const TrainPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : TrainColors.violetDark;
    return ScanTarget(onSelect: onTap, radius: 999, child: _pill(foreground));
  }

  Widget _pill(Color foreground) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? TrainColors.violet : Colors.white,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: foreground),
                  const SizedBox(width: 6),
                ],
                PictoLabel(
                  label,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un écran au style « Compter » : le ciel, un bouton retour, un titre, et
/// la mascotte de l'enfant qui explique quoi faire dans sa bulle.
class TrainPage extends StatelessWidget {
  const TrainPage({
    super.key,
    required this.title,
    required this.child,
    this.bubble,
    this.bubbleHint,
    this.trailing = const [],
    this.hop = false,
    this.scrollWhenShort = false,
    this.onBack,
  });

  final String title;

  /// Ce que dit la mascotte (`null` : pas de mascotte).
  final String? bubble;
  final String? bubbleHint;
  final List<Widget> trailing;

  /// La mascotte fait des bonds (fête).
  final bool hop;
  final Widget child;

  /// Sur un écran bas (téléphone en paysage), toute la page défile au lieu
  /// de se serrer.
  final bool scrollWhenShort;

  /// Ce que fait la flèche (sinon : page d'avant, ou accueil).
  final VoidCallback? onBack;

  static const double shortHeight = 620;

  void _back(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(AppRoutes.home);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final short = size.height < shortHeight;
    final bubble = this.bubble;

    final header = Stack(
      children: [
        const Positioned.fill(child: ClipRect(child: TrainSky())),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, short ? 8 : 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    TrainRoundButton(
                      tooltip: MaterialLocalizations.of(context)
                          .backButtonTooltip,
                      icon: Icons.arrow_back_rounded,
                      onPressed: onBack ?? () => _back(context),
                    ),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: dark ? Colors.white : TrainColors.violetDeep,
                        ),
                      ),
                    ),
                    if (trailing.isEmpty) const SizedBox(width: 48),
                    ...trailing,
                  ],
                ),
                if (bubble != null && !short) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CountingMascot(size: 64, hop: hop),
                      const SizedBox(width: 10),
                      Flexible(
                        child: SpeechBubble(
                          title: bubble,
                          subtitle: bubbleHint,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: trainBackground(context),
      body: short && scrollWhenShort
          ? SingleChildScrollView(child: Column(children: [header, child]))
          : Column(
              children: [
                header,
                Expanded(child: SafeArea(top: false, child: child)),
              ],
            ),
    );
  }
}
