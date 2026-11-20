import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:math' show pi;

import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../settings/settings_provider.dart';

/// Respiration guidée : le cercle grandit 4 s (inspire) puis rétrécit
/// 4 s (expire). Les mots sont affichés et lus doucement.
class BreathingScreen extends ConsumerStatefulWidget {
  const BreathingScreen({super.key});

  @override
  ConsumerState<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends ConsumerState<BreathingScreen>
    with SingleTickerProviderStateMixin {
  static const _phase = Duration(seconds: 4);

  late final AnimationController _controller =
      AnimationController(vsync: this, value: 0);

  int _cycles = 3;
  int _done = 0;
  bool _running = false;
  bool _finished = false;
  bool _inhale = true;

  /// Change à chaque démarrage ou arrêt pour annuler la boucle en cours.
  int _run = 0;

  @override
  void dispose() {
    _run++;
    _controller.dispose();
    super.dispose();
  }

  /// Déplace le cercle vers [target] en 4 s. Animations coupées : le cercle
  /// reste fixe et on attend seulement 4 s.
  Future<void> _move(double target) async {
    if (ref.read(settingsProvider).animationsActives) {
      await _controller.animateTo(target,
          duration: _phase, curve: Curves.easeInOut);
    } else {
      _controller.value = target;
      await Future<void>.delayed(_phase);
    }
  }

  Future<void> _start() async {
    final token = ++_run;
    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    setState(() {
      _running = true;
      _finished = false;
      _done = 0;
    });
    _controller.value = 0;

    for (var i = 0; i < _cycles; i++) {
      if (!mounted || token != _run) return;
      setState(() => _inhale = true);
      tts.speak('calm.inhale'.tr(), language);
      await _move(1);

      if (!mounted || token != _run) return;
      setState(() => _inhale = false);
      tts.speak('calm.exhale'.tr(), language);
      await _move(0);

      if (!mounted || token != _run) return;
      setState(() => _done = i + 1);
    }
    if (mounted && token == _run) {
      setState(() {
        _running = false;
        _finished = true;
      });
    }
  }

  void _stop() {
    _run++;
    _controller.stop();
    setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = Theme.of(context).colorScheme.primary;

    final word = _finished
        ? 'calm.finished'.tr()
        : _running
            ? (_inhale ? 'calm.inhale'.tr() : 'calm.exhale'.tr())
            : '';

    return Scaffold(
      appBar: AppBar(title: Text('calm.breathing'.tr())),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: CustomPaint(
                      painter: _BreathPainter(_controller, color),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: Text(word,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium),
              ),
              if (_running)
                Text('$_done / $_cycles', style: textTheme.titleMedium),
              const SizedBox(height: 16),
              Text('calm.cycles'.tr(), style: textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 3, label: Text('3')),
                  ButtonSegment(value: 5, label: Text('5')),
                  ButtonSegment(value: 10, label: Text('10')),
                ],
                selected: {_cycles},
                onSelectionChanged: _running
                    ? null
                    : (selection) => setState(() => _cycles = selection.first),
              ),
              const SizedBox(height: 16),
              BigButton(
                label: _running ? 'calm.stop'.tr() : 'calm.start'.tr(),
                icon: _running ? Icons.stop : Icons.play_arrow,
                onPressed: _running ? _stop : _start,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un petit ballon souriant qui respire (0 = dégonflé, 1 = gonflé), dans
/// un ciel clair. Sa couleur est la couleur principale du thème : la
/// couleur préférée de l'enfant.
class _BreathPainter extends CustomPainter {
  _BreathPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // Ciel clair, petits nuages et herbe, dans un cadre arrondi.
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size.shortestSide * 0.08)),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFCDEBF7), Color(0xFFF2FAFD)],
        ).createShader(rect),
    );
    _cloud(canvas, Offset(w * 0.18, h * 0.15), size.shortestSide * 0.06);
    _cloud(canvas, Offset(w * 0.82, h * 0.24), size.shortestSide * 0.05);
    final grass = Path()
      ..moveTo(0, h * 0.9)
      ..quadraticBezierTo(w / 2, h * 0.84, w, h * 0.9)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(grass, Paint()..color = const Color(0xFFA9D88B));
    canvas.restore();

    // Le ballon.
    final p = progress.value;
    final center = Offset(w / 2, h * 0.5);
    final maxR = size.shortestSide * 0.34;
    final r = maxR * (0.5 + 0.5 * p);

    canvas.drawCircle(
      center,
      maxR * 1.08,
      Paint()..color = color.withValues(alpha: 0.15),
    );
    canvas.drawCircle(center, r, Paint()..color = color);
    canvas.drawCircle(
      center + Offset(-r * 0.35, -r * 0.4),
      r * 0.18,
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );

    // Visage calme : yeux fermés, joues roses, sourire.
    final line = Paint()
      ..color = const Color(0xFF2E3A46)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.06
      ..strokeCap = StrokeCap.round;
    for (final dx in [-0.3, 0.3]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: center + Offset(r * dx, -r * 0.05),
          width: r * 0.28,
          height: r * 0.2,
        ),
        0,
        pi,
        false,
        line,
      );
    }
    final cheek = Paint()
      ..color = const Color(0xFFF4A3A8).withValues(alpha: 0.7);
    for (final dx in [-0.48, 0.48]) {
      canvas.drawCircle(center + Offset(r * dx, r * 0.18), r * 0.11, cheek);
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: center + Offset(0, r * 0.25),
        width: r * 0.3,
        height: r * 0.18,
      ),
      0,
      pi,
      false,
      line,
    );
  }

  /// Un petit nuage blanc décoratif.
  void _cloud(Canvas canvas, Offset c, double s) {
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(c + Offset(-s, s * 0.2), s * 0.8, white);
    canvas.drawCircle(c, s, white);
    canvas.drawCircle(c + Offset(s, s * 0.2), s * 0.8, white);
  }

  @override
  bool shouldRepaint(_BreathPainter old) => old.color != color;
}