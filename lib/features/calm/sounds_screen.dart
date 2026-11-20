import 'dart:async';
import 'dart:math' show pi, sin;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/widgets/app_card.dart';
import '../../core/widgets/big_button.dart';
import '../../core/widgets/empty_state.dart';
import '../settings/settings_provider.dart';

/// Les trois sons apaisants, avec leur fichier et leur icône.
enum CalmSound {
  rain('assets/sounds/rain.mp3', Icons.water_drop_outlined),
  waves('assets/sounds/waves.mp3', Icons.waves),
  whiteNoise('assets/sounds/white_noise.mp3', Icons.graphic_eq);

  const CalmSound(this.asset, this.icon);

  final String asset;
  final IconData icon;

  String get label => switch (this) {
        CalmSound.rain => 'calm.rain'.tr(),
        CalmSound.waves => 'calm.waves'.tr(),
        CalmSound.whiteNoise => 'calm.white_noise'.tr(),
      };
}

/// Sons apaisants en boucle, avec arrêt automatique et fondu du volume.
class SoundsScreen extends ConsumerStatefulWidget {
  const SoundsScreen({super.key});

  @override
  ConsumerState<SoundsScreen> createState() => _SoundsScreenState();
}

class _SoundsScreenState extends ConsumerState<SoundsScreen> {
  /// Durée du fondu du volume avant l'arrêt.
  static const _fade = Duration(seconds: 10);

  final AudioPlayer _player = AudioPlayer();
  CalmSound? _current;
  int _minutes = 5;
  Timer? _ticker;
  DateTime? _endsAt;

  @override
  void dispose() {
    _ticker?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _play(CalmSound sound) async {
    _ticker?.cancel();
    try {
      await _player.setAsset(sound.asset);
      await _player.setLoopMode(LoopMode.one);
      await _player.setVolume(ref.read(settingsProvider).volume);
    } catch (error) {
      debugPrint('Son apaisant impossible : $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('calm.sound_error'.tr())));
      }
      return;
    }
    if (!mounted) return;

    // Pas de await : en boucle, la lecture ne se termine jamais.
    unawaited(_player.play());
    _endsAt = DateTime.now().add(Duration(minutes: _minutes));
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    setState(() => _current = sound);
  }

  /// Arrête à l'heure prévue, et baisse le volume pendant les 10 dernières
  /// secondes.
  void _tick() {
    final end = _endsAt;
    if (end == null) return;
    final remaining = end.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _stop();
      return;
    }
    if (remaining >= _fade) return;
    final base = ref.read(settingsProvider).volume;
    _player.setVolume(base * remaining.inMilliseconds / _fade.inMilliseconds);
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    _endsAt = null;
    await _player.stop();
    if (mounted) setState(() => _current = null);
  }

  @override
  Widget build(BuildContext context) {
    final soundOn = ref.watch(settingsProvider.select((s) => s.sonActive));
    final textTheme = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;

    // Son coupé dans les réglages : on ne propose pas les sons.
    if (!soundOn) {
      return Scaffold(
        appBar: AppBar(title: Text('calm.sounds'.tr())),
        body: SafeArea(
          child: EmptyState(
            message: 'calm.sound_off'.tr(),
            icon: Icons.volume_off_outlined,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('calm.sounds'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
          for (final sound in CalmSound.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DecoratedBox(
                  // Le son qui joue est entouré.
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: _current == sound ? primary : Colors.transparent,
                      width: 4,
                    ),
                  ),
                  child: AppCard(
                    onTap: () => _play(sound),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 140,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _SoundScenePainter(sound),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  sound.label,
                                  style: textTheme.titleLarge,
                                ),
                              ),
                              if (_current == sound)
                                Icon(Icons.volume_up, size: 32, color: primary),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text('calm.timer'.tr(), style: textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final m in const [2, 5, 10])
                  ButtonSegment(
                    value: m,
                    label: Text('calm.minutes'.tr(args: ['$m'])),
                  ),
              ],
              selected: {_minutes},
              // Le choix ne change pas pendant qu'un son joue.
              onSelectionChanged: _current != null
                  ? null
                  : (selection) => setState(() => _minutes = selection.first),
            ),
            if (_current != null) ...[
              const SizedBox(height: 24),
              BigButton(
                label: 'calm.stop'.tr(),
                icon: Icons.stop,
                onPressed: _stop,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Petite scène illustrée de chaque son.
class _SoundScenePainter extends CustomPainter {
  const _SoundScenePainter(this.sound);

  final CalmSound sound;

  @override
  void paint(Canvas canvas, Size size) {
    switch (sound) {
      case CalmSound.rain:
        _rain(canvas, size);
      case CalmSound.waves:
        _waves(canvas, size);
      case CalmSound.whiteNoise:
        _noise(canvas, size);
    }
  }

  /// Un nuage qui pleut doucement.
  void _rain(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final s = size.height;
    final cx = size.width / 2;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9FB4C7), Color(0xFFDCE6EE)],
        ).createShader(rect),
    );
    final cloud = Paint()..color = const Color(0xFFF5F8FB);
    for (final p in const [
      Offset(-0.35, 0.05),
      Offset(-0.12, -0.08),
      Offset(0.12, -0.05),
      Offset(0.33, 0.06),
    ]) {
      canvas.drawCircle(
        Offset(cx + p.dx * s, s * 0.32 + p.dy * s),
        s * 0.17,
        cloud,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, s * 0.42),
          width: s * 0.95,
          height: s * 0.2,
        ),
        Radius.circular(s * 0.1),
      ),
      cloud,
    );
    final drop = Paint()
      ..color = const Color(0xFF5B8DB8)
      ..strokeWidth = s * 0.025
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final x = cx + (i - 4) * s * 0.12;
      final y = s * (0.62 + (i.isEven ? 0.0 : 0.12));
      canvas.drawLine(Offset(x, y), Offset(x - s * 0.03, y + s * 0.1), drop);
    }
  }

  /// La mer et le soleil.
  void _waves(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFBFE6F7),
    );
    canvas.drawCircle(
      Offset(w * 0.8, h * 0.3),
      h * 0.14,
      Paint()..color = const Color(0xFFFFD65C),
    );
    const colors = [Color(0xFF7FC0E3), Color(0xFF4E9DCB), Color(0xFF2F7AAE)];
    for (var k = 0; k < 3; k++) {
      final base = h * (0.5 + k * 0.17);
      final path = Path()..moveTo(0, base);
      for (var x = 0.0; x <= w; x += 4) {
        path.lineTo(x, base + sin(x / w * 4 * pi + k) * h * 0.05);
      }
      path
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, Paint()..color = colors[k]);
    }
  }

  /// Un ciel de nuit avec des ondes douces (bruit blanc).
  void _noise(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B3A67), Color(0xFF4A5C93)],
        ).createShader(rect),
    );
    final star = Paint()..color = const Color(0xFFFFE9A3);
    for (final s in const [
      Offset(0.1, 0.2),
      Offset(0.25, 0.7),
      Offset(0.85, 0.75),
      Offset(0.92, 0.25),
      Offset(0.7, 0.15),
    ]) {
      canvas.drawCircle(Offset(s.dx * w, s.dy * h), 2.5, star);
    }
    final center = Offset(w / 2, h / 2);
    for (var k = 1; k <= 3; k++) {
      final arc = Paint()
        ..color = Colors.white.withValues(alpha: 0.7 - k * 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.035
        ..strokeCap = StrokeCap.round;
      final box = Rect.fromCircle(center: center, radius: h * 0.12 * k);
      canvas.drawArc(box, -pi / 4, pi / 2, false, arc);
      canvas.drawArc(box, pi * 3 / 4, pi / 2, false, arc);
    }
    canvas.drawCircle(
      center,
      h * 0.06,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_SoundScenePainter old) => old.sound != sound;
}