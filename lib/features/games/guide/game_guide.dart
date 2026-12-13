import 'dart:async';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lottie/lottie.dart';

import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';

/// Ce que la main de la mascotte montre : toucher [to], ou glisser de
/// [from] vers [to]. Rectangles en coordonnées de l'écran.
class GuideDemo {
  const GuideDemo.tap(this.to) : from = null;
  const GuideDemo.drag(Rect this.from, this.to);

  final Rect? from;
  final Rect to;

  bool get isDrag => from != null;
}

/// Le rectangle à l'écran du widget de [key], `null` s'il n'est pas
/// affiché.
Rect? globalRectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// La mascotte des jeux (chat, ours ou lapin animés), choisie par le
/// parent. Toucher la mascotte lui fait redire la consigne ([onTap]).
/// Mascotte désactivée : l'avatar de l'enfant, comme avant.
class GuideMascot extends ConsumerWidget {
  const GuideMascot({super.key, this.size = 72, this.onTap, this.hop = false});

  final double size;
  final VoidCallback? onTap;

  /// Saute de joie (fin de partie).
  final bool hop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mascot = ref.watch(settingsProvider.select((s) => s.mascotte));
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    final asset = mascot.animation;
    final Widget face = asset == null
        ? CountingMascot(size: size, hop: hop)
        : Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(size * 0.04),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: TrainColors.violetLight,
                width: max(3, size * 0.04),
              ),
              boxShadow: [
                BoxShadow(
                  color: TrainColors.violet.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Lottie.asset(
              asset,
              animate: animated,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  CountingMascot(size: size),
            ),
          );
    final shown = asset != null && hop ? Hop(child: face) : face;
    if (onTap == null) return ExcludeSemantics(child: shown);
    return Semantics(
      button: true,
      label: 'games.guide.mascot'.tr(),
      child: GestureDetector(onTap: onTap, child: shown),
    );
  }
}

/// Entoure un jeu : au début de la partie, la main de la mascotte montre
/// où toucher (ou quoi faire glisser) ; après [idle] sans aucun appui,
/// elle refait la démonstration. Rien si la mascotte est désactivée.
///
/// [demo] est appelé au moment de montrer : il renvoie ce qu'il faut faire
/// maintenant (ou `null` s'il n'y a rien à montrer).
class GameGuide extends ConsumerStatefulWidget {
  const GameGuide({
    super.key,
    required this.demo,
    required this.child,
    this.idle = const Duration(seconds: 10),
    this.firstDelay = const Duration(milliseconds: 900),
  });

  final GuideDemo? Function() demo;
  final Widget child;
  final Duration idle;

  /// Attente avant la première démonstration (le temps d'entendre la
  /// consigne).
  final Duration firstDelay;

  @override
  ConsumerState<GameGuide> createState() => _GameGuideState();
}

class _GameGuideState extends ConsumerState<GameGuide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  Timer? _timer;

  /// La démonstration en cours, en coordonnées de ce widget.
  ({Rect? from, Rect to})? _shown;

  bool get _enabled => ref.read(settingsProvider).mascotte.animation != null;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.firstDelay, _show);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _restartIdle() {
    _timer?.cancel();
    _timer = Timer(widget.idle, _show);
  }

  Future<void> _show() async {
    if (!mounted) return;
    final demo = _enabled ? widget.demo() : null;
    final box = context.findRenderObject();
    if (demo == null || box is! RenderBox || !box.hasSize) {
      _restartIdle();
      return;
    }
    Rect local(Rect rect) => box.globalToLocal(rect.topLeft) & rect.size;
    final from = demo.from;
    setState(
      () => _shown = (
        from: from == null ? null : local(from),
        to: local(demo.to),
      ),
    );
    _controller.duration = Duration(milliseconds: demo.isDrag ? 2200 : 1700);
    try {
      await _controller.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() => _shown = null);
    _restartIdle();
  }

  /// Un appui de l'enfant : la main disparaît, et le compte à rebours
  /// repart de zéro.
  void _onTouch(PointerDownEvent event) {
    if (_shown != null) {
      _controller.stop();
      setState(() => _shown = null);
    }
    _restartIdle();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onTouch,
      child: Stack(
        children: [
          widget.child,
          if (shown != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomSingleChildLayout(
                    delegate: _HandPosition(
                      _handAt(shown, animated ? _controller.value : 0.5),
                    ),
                    child: _Hand(
                      pressed: _pressed(shown, _controller.value),
                      opacity: _opacity(_controller.value),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Où est le bout du doigt à l'instant [t] (de 0 à 1).
  static Offset _handAt(({Rect? from, Rect to}) shown, double t) {
    final to = shown.to.center;
    final from = shown.from?.center;
    if (from != null) {
      // Glisser : appui sur la pièce, trajet, lâcher.
      final move = Curves.easeInOut.transform(((t - 0.2) / 0.6).clamp(0, 1));
      return Offset.lerp(from, to, move)!;
    }
    // Toucher : la main arrive d'en bas à droite, puis appuie.
    final start = to + const Offset(70, 90);
    final move = Curves.easeOut.transform((t / 0.45).clamp(0, 1));
    return Offset.lerp(start, to, move)!;
  }

  static bool _pressed(({Rect? from, Rect to}) shown, double t) =>
      shown.from != null ? t > 0.12 && t < 0.85 : t > 0.48 && t < 0.68;

  static double _opacity(double t) {
    if (t < 0.1) return t / 0.1;
    if (t > 0.88) return ((1 - t) / 0.12).clamp(0, 1);
    return 1;
  }
}

/// Place la main pour que le bout du doigt soit sur [tip].
class _HandPosition extends SingleChildLayoutDelegate {
  const _HandPosition(this.tip);

  final Offset tip;

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      tip - Offset(childSize.width * 0.42, childSize.height * 0.08);

  @override
  bool shouldRelayout(_HandPosition oldDelegate) => oldDelegate.tip != tip;
}

/// La main qui montre : un doigt blanc bordé, avec un rond doux quand il
/// appuie.
class _Hand extends StatelessWidget {
  const _Hand({required this.pressed, required this.opacity});

  final bool pressed;
  final double opacity;

  static const double size = 64;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (pressed)
              Positioned(
                left: size * 0.42 - 22,
                top: size * 0.08 - 22,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: TrainColors.star.withValues(alpha: 0.45),
                  ),
                ),
              ),
            AnimatedScale(
              scale: pressed ? 0.88 : 1,
              duration: const Duration(milliseconds: 120),
              child: const Stack(
                children: [
                  Icon(
                    Icons.touch_app_rounded,
                    size: size,
                    color: TrainColors.violetDeep,
                  ),
                  Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.touch_app_rounded,
                      size: size - 8,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
