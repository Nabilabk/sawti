import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_provider.dart';

/// Chargement en squelette : des cartes grises à la forme du contenu qui
/// arrive, avec un reflet qui passe doucement (« shimmer »). Remplace les
/// cercles qui tournent dans l'espace parent. Animations coupées : le
/// squelette reste immobile.
class SkeletonList extends ConsumerStatefulWidget {
  const SkeletonList({super.key, this.count = 4, this.padding});

  /// Nombre de lignes affichées.
  final int count;
  final EdgeInsetsGeometry? padding;

  @override
  ConsumerState<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends ConsumerState<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Réglage « animations » du parent. Sans réglages chargés (tests,
  /// premier lancement), on suit le réglage d'accessibilité du téléphone.
  bool _animationsOn(BuildContext context) {
    try {
      return ref.watch(settingsProvider.select((s) => s.animationsActives));
    } on Object {
      return !MediaQuery.disableAnimationsOf(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final animated = _animationsOn(context);
    if (animated && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animated && _controller.isAnimating) {
      _controller.stop();
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF2A3442) : const Color(0xFFECE6DA);
    final light = dark ? const Color(0xFF384456) : const Color(0xFFF7F3EA);

    // Chaque ligne s'éclaire un peu après la précédente : une vague
    // douce qui descend la liste.
    Color shade(int row) {
      if (!animated) return base;
      final wave =
          (math.sin((_controller.value - row * 0.12) * 2 * math.pi) + 1) / 2;
      return Color.lerp(base, light, wave)!;
    }

    Widget bar(Color color, double height) => Container(
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );

    Widget rows() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.count; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF1F2733) : Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: shade(i),
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                        widthFactor: i.isEven ? 0.7 : 0.55,
                        child: bar(shade(i), 14),
                      ),
                      const SizedBox(height: 10),
                      FractionallySizedBox(
                        widthFactor: i.isEven ? 0.4 : 0.5,
                        child: bar(shade(i), 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: ExcludeSemantics(
        child: Padding(
          padding: widget.padding ?? EdgeInsets.zero,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => rows(),
          ),
        ),
      ),
    );
  }
}
