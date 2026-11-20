import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_provider.dart';

/// Effet « pop » au toucher : l'élément grossit un peu, puis revient
/// doucement, même après un appui très court. Petite vibration sur
/// téléphone. Animations coupées : pas d'effet visuel.
///
/// N'empêche pas l'élément de réagir à l'appui (il écoute seulement).
class PopOnTap extends ConsumerStatefulWidget {
  const PopOnTap({super.key, required this.child, this.scale = 1.08});

  final Widget child;

  /// Taille au sommet du « pop » (1.08 = 8 % plus grand).
  final double scale;

  @override
  ConsumerState<PopOnTap> createState() => _PopOnTapState();
}

class _PopOnTapState extends ConsumerState<PopOnTap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    reverseDuration: const Duration(milliseconds: 260),
  );

  /// Le doigt est déjà relevé : revenir dès que la carte a fini de grossir.
  bool _released = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _down() {
    HapticFeedback.selectionClick();
    if (!ref.read(settingsProvider).animationsActives) return;
    _released = false;
    _controller.forward().then((_) {
      if (_released && mounted) _controller.reverse();
    });
  }

  void _up() {
    _released = true;
    // Si la carte a déjà fini de grossir, elle revient tout de suite ;
    // sinon, elle reviendra à la fin de l'aller (voir _down).
    if (!_controller.isAnimating) _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _down(),
      onPointerUp: (_) => _up(),
      onPointerCancel: (_) => _up(),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Transform.scale(
          scale: 1 + (widget.scale - 1) *
              Curves.easeOut.transform(_controller.value),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}