import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Dessine le cercle qui respire (0 = petit, 1 = grand).
class _BreathPainter extends CustomPainter {
  _BreathPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;
    final radius = maxRadius * (0.4 + 0.6 * progress.value);

    canvas.drawCircle(
      center,
      maxRadius,
      Paint()..color = color.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = color.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      center,
      radius * 0.6,
      Paint()..color = color.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_BreathPainter old) => old.color != color;
}