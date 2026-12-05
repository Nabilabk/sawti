import 'dart:async';
import 'dart:math' show pi, sin;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../settings/settings_provider.dart';

/// Les sons apaisants, dans l'ordre de la playlist, avec leur fichier et
/// leur icône.
enum CalmSound {
  rain('assets/sounds/rain.mp3', Icons.water_drop_outlined),
  waves('assets/sounds/waves.mp3', Icons.waves),
  whiteNoise('assets/sounds/white_noise.mp3', Icons.graphic_eq),
  forest('assets/sounds/forest.mp3', Icons.forest);

  const CalmSound(this.asset, this.icon);

  final String asset;
  final IconData icon;

  String get label => switch (this) {
    CalmSound.rain => 'calm.rain'.tr(),
    CalmSound.waves => 'calm.waves'.tr(),
    CalmSound.whiteNoise => 'calm.white_noise'.tr(),
    CalmSound.forest => 'calm.forest'.tr(),
  };
}

/// Sons apaisants : toucher un son le démarre, toucher un autre son le
/// remplace (avec un petit fondu), toucher le son en cours l'arrête. Après
/// une minute, la playlist passe au son suivant (pluie, vagues, bruit
/// blanc, forêt, puis on recommence). Le minuteur arrête tout en baissant
/// doucement le volume. Le son s'arrête aussi en quittant l'écran ou quand
/// l'app passe en arrière-plan.
class SoundsScreen extends ConsumerStatefulWidget {
  const SoundsScreen({super.key});

  @override
  ConsumerState<SoundsScreen> createState() => _SoundsScreenState();
}

class _SoundsScreenState extends ConsumerState<SoundsScreen>
    with WidgetsBindingObserver {
  /// Durée de chaque son avant de passer au suivant.
  static const _segment = Duration(minutes: 1);

  /// Fondu entre deux sons (le son baisse, puis le suivant monte).
  static const _crossFade = Duration(seconds: 2);

  /// Durée du fondu du volume avant l'arrêt du minuteur.
  static const _fade = Duration(seconds: 10);

  final AudioPlayer _player = AudioPlayer();

  /// Position du son en cours dans la playlist (`null` : rien ne joue).
  int? _index;
  int _minutes = 5;
  Timer? _ticker;

  /// Fin du minuteur.
  DateTime? _endsAt;

  /// Début du son en cours (pour le fondu et le passage au suivant).
  DateTime? _segmentStart;

  /// Un changement de son est en cours (fondu, chargement).
  bool _switching = false;

  /// Change à chaque démarrage ou arrêt, pour annuler un changement de
  /// son devenu inutile.
  int _session = 0;

  /// Change à chaque clic sur un son : un changement plus récent annule
  /// celui qui était en cours.
  int _switchId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session++;
    _switchId++;
    _ticker?.cancel();
    _player.dispose();
    super.dispose();
  }

  /// L'app passe en arrière-plan (ou l'onglet est caché sur le web) :
  /// on arrête le son.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_stop());
    }
  }

  /// Démarre la playlist au son [index] et lance le minuteur.
  void _start(int index) {
    _session++;
    _endsAt = DateTime.now().add(Duration(minutes: _minutes));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    unawaited(_switchTo(index));
  }

  /// Passe au son [index] : le son actuel baisse vite puis s'arrête, le
  /// nouveau démarre à volume nul puis monte (voir [_volumeAt]). Un clic
  /// plus récent annule ce changement.
  Future<void> _switchTo(int index) async {
    final id = ++_switchId;
    final session = _session;
    bool cancelled() => !mounted || id != _switchId || session != _session;

    _switching = true;
    setState(() => _index = index);
    try {
      if (_player.playing) {
        final from = _player.volume;
        for (var step = 3; step >= 0; step--) {
          await _player.setVolume(from * step / 3);
          await Future<void>.delayed(const Duration(milliseconds: 80));
          if (cancelled()) return;
        }
      }
      // On arrête l'ancien son avant d'en charger un autre (sinon, sur le
      // web, l'ancien peut continuer de jouer).
      await _player.stop();
      if (cancelled()) return;
      await _player.setAsset(CalmSound.values[index].asset);
      await _player.setLoopMode(LoopMode.one);
      await _player.setVolume(0);
      if (cancelled()) return;
      // Pas de await : en boucle, la lecture ne se termine jamais.
      unawaited(_player.play());
      _segmentStart = DateTime.now();
    } catch (error) {
      // Un chargement interrompu par un clic plus récent n'est pas une
      // erreur à montrer.
      if (!mounted || cancelled()) return;
      debugPrint('Son apaisant impossible : $error');
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('calm.sound_error'.tr())));
      unawaited(_stop());
    } finally {
      if (id == _switchId) _switching = false;
    }
  }

  /// Volume à l'instant [now] : celui des réglages, baissé pendant les
  /// fondus (début et fin de chaque son, fin du minuteur).
  double _volumeAt(DateTime now) {
    final base = ref.read(settingsProvider).volume;
    final start = _segmentStart;
    final end = _endsAt;
    if (start == null || end == null) return base;
    double ratio(Duration d, Duration over) =>
        (d.inMilliseconds / over.inMilliseconds).clamp(0.0, 1.0);
    final sinceStart = now.difference(start);
    return base *
        ratio(sinceStart, _crossFade) *
        ratio(_segment - sinceStart, _crossFade) *
        ratio(end.difference(now), _fade);
  }

  /// Toutes les 250 ms : arrêt à la fin du minuteur, passage au son
  /// suivant après une minute, et volume des fondus.
  void _tick() {
    final index = _index;
    final end = _endsAt;
    final start = _segmentStart;
    if (index == null || end == null || start == null || _switching) return;
    final now = DateTime.now();
    if (!now.isBefore(end)) {
      unawaited(_stop());
      return;
    }
    if (now.difference(start) >= _segment) {
      unawaited(_switchTo((index + 1) % CalmSound.values.length));
      return;
    }
    _player.setVolume(_volumeAt(now));
  }

  Future<void> _stop() async {
    _session++;
    _switchId++;
    _switching = false;
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
    _segmentStart = null;
    if (mounted) setState(() => _index = null);
    await _player.stop();
  }

  /// Toucher un son : le démarre (ou le met à la place du son en cours).
  /// Toucher le son en cours : l'arrête.
  void _onTap(int index) {
    if (_index == index) {
      unawaited(_stop());
    } else if (_index == null) {
      _start(index);
    } else {
      unawaited(_switchTo(index));
    }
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
            Text(
              'calm.sounds_hint'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < CalmSound.values.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DecoratedBox(
                  // Le son qui joue est entouré.
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: _index == i ? primary : Colors.transparent,
                      width: 4,
                    ),
                  ),
                  child: AppCard(
                    onTap: () => _onTap(i),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 140,
                          width: double.infinity,
                          // Dessin décoratif : le nom du son est lu dessous.
                          child: ExcludeSemantics(
                            child: CustomPaint(
                              painter: _SoundScenePainter(CalmSound.values[i]),
                            ),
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
                                  CalmSound.values[i].label,
                                  style: textTheme.titleLarge,
                                ),
                              ),
                              if (_index == i) ...[
                                 Icon(
                                  Icons.volume_up,
                                  size: 32,
                                  color: primary,
                                  semanticLabel: 'calm.playing'.tr(),
                                ),
                                const SizedBox(width: 8),
                              ],
                              // Triangle pour jouer, carré pour arrêter.
                              IconButton.filledTonal(
                                iconSize: 32,
                                tooltip: _index == i
                                    ? 'calm.stop'.tr()
                                    : 'calm.start'.tr(),
                                onPressed: () => _onTap(i),
                                icon: Icon(
                                  _index == i
                                      ? Icons.stop_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                              ),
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
              // Pendant la lecture, un nouveau choix relance le minuteur.
              onSelectionChanged: (selection) {
                setState(() => _minutes = selection.first);
                if (_index != null) {
                  _endsAt = DateTime.now().add(Duration(minutes: _minutes));
                }
              },
            ),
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
      case CalmSound.forest:
        _forest(canvas, size);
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

  /// Des sapins, une colline et deux oiseaux (forêt).
  void _forest(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD4F0DC), Color(0xFFF0F9F2)],
        ).createShader(rect),
    );
    canvas.drawCircle(
      Offset(w * 0.15, h * 0.25),
      h * 0.11,
      Paint()..color = const Color(0xFFFFE08A),
    );
    final hill = Path()
      ..moveTo(0, h * 0.8)
      ..quadraticBezierTo(w * 0.5, h * 0.68, w, h * 0.8)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF9FD27F));

    final trunk = Paint()..color = const Color(0xFF8B5E3C);
    const trees = [
      (0.30, 0.55, Color(0xFF3E8E5A)),
      (0.48, 0.70, Color(0xFF57A86F)),
      (0.66, 0.60, Color(0xFF3E8E5A)),
      (0.84, 0.48, Color(0xFF57A86F)),
    ];
    for (final (x, height, color) in trees) {
      final cx = w * x;
      final top = h * (0.8 - height);
      final base = h * 0.78;
      canvas.drawRect(
        Rect.fromLTWH(cx - h * 0.025, base - h * 0.06, h * 0.05, h * 0.1),
        trunk,
      );
      final leaves = Paint()..color = color;
      for (var k = 0; k < 2; k++) {
        final y0 = top + (base - top) * k * 0.35;
        final half = h * (0.10 + k * 0.04);
        canvas.drawPath(
          Path()
            ..moveTo(cx, y0)
            ..lineTo(cx - half, base - h * 0.04 - (1 - k) * h * 0.12)
            ..lineTo(cx + half, base - h * 0.04 - (1 - k) * h * 0.12)
            ..close(),
          leaves,
        );
      }
    }

    final bird = Paint()
      ..color = const Color(0xFF4A5A6A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.02
      ..strokeCap = StrokeCap.round;
    for (final b in const [Offset(0.42, 0.18), Offset(0.55, 0.26)]) {
      final c = Offset(b.dx * w, b.dy * h);
      final s = h * 0.05;
      canvas.drawArc(
        Rect.fromCenter(center: c - Offset(s / 2, 0), width: s, height: s),
        pi,
        pi * 0.8,
        false,
        bird,
      );
      canvas.drawArc(
        Rect.fromCenter(center: c + Offset(s / 2, 0), width: s, height: s),
        pi * 1.2,
        pi * 0.8,
        false,
        bird,
      );
    }
  }

  @override
  bool shouldRepaint(_SoundScenePainter old) => old.sound != sound;
}
