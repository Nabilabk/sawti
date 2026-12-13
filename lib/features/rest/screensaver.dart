import 'dart:async';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../settings/settings_provider.dart';

/// Chemins où l'écran de veille ne vient jamais : espace parent, accueil
/// guidé, coin calme (respiration, sons : l'enfant ne touche pas l'écran),
/// lecture d'une histoire, humeur, « Ma carte » (lue par un adulte).
const List<String> _noScreensaver = [
  '/parent',
  '/onboarding',
  '/calm',
  '/stories/',
  '/mood',
  '/who',
  '/about',
  '/ma-carte',
];

/// Vrai si l'écran de veille peut apparaître sur [path].
bool screensaverAllowedOn(String path) => !_noScreensaver.any(path.startsWith);

/// Après [idleDelay] sans toucher l'écran côté enfant, un écran de veille
/// apaisant recouvre l'app : bulles qui montent lentement, lumière
/// réduite (immobiles si les animations sont coupées). Un appui le
/// retire, et l'enfant retrouve l'écran où il était.
class ScreensaverHost extends ConsumerStatefulWidget {
  const ScreensaverHost({super.key, required this.router, required this.child});

  static const Duration idleDelay = Duration(minutes: 2);

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<ScreensaverHost> createState() => _ScreensaverHostState();
}

class _ScreensaverHostState extends ConsumerState<ScreensaverHost> {
  Timer? _idle;
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_activity);
    HardwareKeyboard.instance.addHandler(_onKey);
    _activity();
  }

  @override
  void dispose() {
    _idle?.cancel();
    widget.router.routerDelegate.removeListener(_activity);
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// Clavier ou contacteur (balayage) : compte comme un appui.
  bool _onKey(KeyEvent event) {
    if (_showing) {
      _wake();
      return true;
    }
    _activity();
    return false;
  }

  /// L'enfant a touché l'écran (ou changé d'écran) : on recommence à
  /// compter.
  void _activity() {
    _idle?.cancel();
    if (!mounted || _showing) return;
    _idle = Timer(ScreensaverHost.idleDelay, _sleep);
  }

  void _sleep() {
    if (!mounted) return;
    final enabled = ref.read(settingsProvider).ecranVeille;
    final path = widget.router.currentPath;
    if (!enabled || !screensaverAllowedOn(path)) return _activity();
    setState(() => _showing = true);
  }

  void _wake() {
    if (!mounted) return;
    setState(() => _showing = false);
    _activity();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (!_showing) _activity();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_showing) Positioned.fill(child: _Screensaver(onWake: _wake)),
        ],
      ),
    );
  }
}

class _Screensaver extends ConsumerStatefulWidget {
  const _Screensaver({required this.onWake});

  final VoidCallback onWake;

  @override
  ConsumerState<_Screensaver> createState() => _ScreensaverState();
}

class _ScreensaverState extends ConsumerState<_Screensaver>
    with SingleTickerProviderStateMixin {
  /// Un tour complet des bulles : très lent.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );

  @override
  void initState() {
    super.initState();
    if (ref.read(settingsProvider).animationsActives) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'settings.screensaver_wake'.tr(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onWake,
        child: ColoredBox(
          // Lumière réduite : fond nuit presque opaque.
          color: const Color(0xF20B1A2B),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: BubblesPainter(_controller)),
              Align(
                alignment: const Alignment(0, 0.85),
                child: Text(
                  'settings.screensaver_wake'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0x88FFFFFF),
                    fontSize: 18,
                    decoration: TextDecoration.none,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Des bulles douces qui montent lentement (une position fixe si
/// l'animation est arrêtée). Utilisé aussi par « Bonne nuit ».
class BubblesPainter extends CustomPainter {
  BubblesPainter(this.progress, {this.count = 18}) : super(repaint: progress);

  final Animation<double> progress;
  final int count;

  /// Couleurs pastel, vives mais douces (comme des bulles de savon).
  static const _colors = [
    Color(0xFF7FC8F8), // bleu ciel
    Color(0xFFFFB5C8), // rose
    Color(0xFF9EE6B8), // vert menthe
    Color(0xFFFFD97A), // jaune
    Color(0xFFC6B3FF), // lilas
    Color(0xFFFFB98A), // orange doux
  ];

  /// Une petite étoile à 5 branches, centrée en [c].
  static Path _star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r : r * 0.45;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(angle), math.sin(angle)) * radius;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  /// Un petit cœur, centré en [c].
  static Path _heart(Offset c, double r) {
    return Path()
      ..moveTo(c.dx, c.dy + r * 0.8)
      ..cubicTo(
        c.dx - r * 1.3,
        c.dy - r * 0.1,
        c.dx - r * 0.6,
        c.dy - r * 1.1,
        c.dx,
        c.dy - r * 0.35,
      )
      ..cubicTo(
        c.dx + r * 0.6,
        c.dy - r * 1.1,
        c.dx + r * 1.3,
        c.dy - r * 0.1,
        c.dx,
        c.dy + r * 0.8,
      )
      ..close();
  }

  /// Un visage qui sourit : deux yeux, des joues roses, un sourire.
  static void _face(Canvas canvas, Offset c, double r, double blink) {
    final ink = Paint()..color = const Color(0xCC2E3A46);
    final eyeY = c.dy - r * 0.12;
    for (final dx in [-0.32, 0.32]) {
      final eye = Offset(c.dx + dx * r, eyeY);
      // Clignement très lent : l'œil devient un trait un instant.
      canvas.drawOval(
        Rect.fromCenter(
          center: eye,
          width: r * 0.16,
          height: r * 0.2 * (1 - blink * 0.85),
        ),
        ink,
      );
      canvas.drawCircle(
        Offset(eye.dx + dx * r * 0.25, c.dy + r * 0.18),
        r * 0.12,
        Paint()..color = const Color(0x66FF7A9A),
      );
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy + r * 0.12),
        width: r * 0.5,
        height: r * 0.4,
      ),
      0.2,
      math.pi - 0.4,
      false,
      Paint()
        ..color = const Color(0xCC2E3A46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, r * 0.07)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Toujours les mêmes bulles : graine fixe.
    final random = math.Random(7);
    final t = progress.value;
    for (var i = 0; i < count; i++) {
      final radius = 18 + random.nextDouble() * 42;
      final x0 = random.nextDouble();
      final phase = random.nextDouble();
      final speed = 0.6 + random.nextDouble() * 0.8;
      final y = 1.15 - ((phase + t * speed) % 1.0) * 1.3;
      final wave = (t * speed + phase) * 2 * math.pi;
      final sway = math.sin(wave) * 0.03;
      final center = Offset((x0 + sway) * size.width, y * size.height);
      final color = _colors[i % _colors.length];

      // La bulle se dandine un peu (légèrement écrasée puis étirée).
      final wobble = 1 + math.sin(wave * 3) * 0.04;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(wobble, 2 - wobble);
      final rect = Rect.fromCircle(center: Offset.zero, radius: radius);

      // Bulle de savon : plus claire au centre, bord coloré.
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.35),
            colors: [
              color.withValues(alpha: 0.18),
              color.withValues(alpha: 0.32),
              color.withValues(alpha: 0.55),
            ],
            stops: const [0, 0.75, 1],
          ).createShader(rect),
      );
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..color = color.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      // Reflets : un arc et un petit point, comme sur une vraie bulle.
      canvas.drawArc(
        rect.deflate(radius * 0.22),
        math.pi * 1.05,
        math.pi * 0.42,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2, radius * 0.1)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(-radius * 0.2, -radius * 0.62),
        radius * 0.07,
        Paint()..color = Colors.white.withValues(alpha: 0.6),
      );

      // Un petit ami dans certaines bulles.
      final inside = radius * 0.5;
      switch (i % 4) {
        case 0:
          // Clignement : un court instant à chaque tour de la bulle.
          final blink = (math.sin(wave * 2) > 0.97) ? 1.0 : 0.0;
          // Un fond clair derrière le visage : il se voit sur la nuit.
          canvas.drawCircle(
            Offset.zero,
            radius * 0.72,
            Paint()
              ..color = Color.lerp(
                color,
                Colors.white,
                0.45,
              )!.withValues(alpha: 0.7),
          );
          _face(canvas, Offset.zero, radius * 0.85, blink);
        case 1:
          canvas.drawPath(
            _star(Offset.zero, inside),
            Paint()..color = const Color(0xCCFFE08A),
          );
        case 2:
          canvas.drawPath(
            _heart(Offset.zero, inside * 0.8),
            Paint()..color = const Color(0xBBFF9DB5),
          );
      }
      canvas.restore();
    }

    // Quelques petites étincelles qui scintillent doucement.
    for (var i = 0; i < count ~/ 2; i++) {
      final p = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      final glow =
          (math.sin((t * 6 + random.nextDouble()) * 2 * math.pi) + 1) / 2;
      canvas.drawPath(
        _star(p, 3 + glow * 4),
        Paint()..color = Colors.white.withValues(alpha: 0.15 + glow * 0.35),
      );
    }
  }

  @override
  bool shouldRepaint(BubblesPainter oldDelegate) => false;
}
