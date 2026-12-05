import 'dart:async';
import 'dart:math' show pi;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../settings/settings_provider.dart';

/// Respiration libre : le ballon grandit 4 s (inspire) puis rétrécit 4 s
/// (expire), en continu, jusqu'à ce que l'enfant appuie sur « Arrêter ».
/// Il revient alors doucement à sa taille de départ et de doux
/// applaudissements saluent la séance (sauf si le son est coupé).
/// Animations coupées : le ballon ne bouge pas, mais les mots « Inspire »
/// et « Expire » continuent d'alterner.
class BreathingScreen extends ConsumerStatefulWidget {
  const BreathingScreen({super.key});

  @override
  ConsumerState<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends ConsumerState<BreathingScreen>
    with SingleTickerProviderStateMixin {
  static const _phase = Duration(seconds: 4);
  static const _backToStart = Duration(milliseconds: 1200);
  static const _applause = 'assets/sounds/applause.mp3';

  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 0,
  );

  bool _running = false;
  bool _finished = false;
  bool _inhale = true;

  /// Respirations complètes (inspire + expire) de la séance.
  int _breaths = 0;

  /// Respirations et étoiles déjà enregistrées pour cette séance (quand
  /// l'enfant appuie sur « Continuer », on n'enregistre que la suite).
  int _savedBreaths = 0;
  int _savedStars = 0;

  /// Début de la séance en cours (pour enregistrer sa durée).
  DateTime? _startedAt;

  /// Change à chaque démarrage ou arrêt pour annuler la boucle en cours.
  int _run = 0;

  @override
  void dispose() {
    _run++;
    _controller.dispose();
    super.dispose();
  }

  /// Déplace le ballon vers [target] en 4 s. Animations coupées : le ballon
  /// reste fixe et on attend seulement 4 s.
  Future<void> _move(double target) async {
    if (ref.read(settingsProvider).animationsActives) {
      await _controller.animateTo(
        target,
        duration: _phase,
        curve: Curves.easeInOut,
      );
    } else {
      _controller.value = 0;
      await Future<void>.delayed(_phase);
    }
  }

  /// Respire en boucle jusqu'à l'arrêt.
  /// Respire en boucle jusqu'à l'arrêt. [fresh] : nouvelle séance (le
  /// compteur repart de 0). Sinon, « Continuer » : le compteur reprend.
  Future<void> _start({bool fresh = true}) async {
    final token = ++_run;
    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    _startedAt = DateTime.now();
    setState(() {
      _running = true;
      _finished = false;
      if (fresh) {
        _breaths = 0;
        _savedBreaths = 0;
        _savedStars = 0;
      }
    });
    _controller.value = 0;

    while (mounted && token == _run) {
      setState(() => _inhale = true);
      tts.speak('calm.inhale'.tr(), language);
      await _move(1);

      if (!mounted || token != _run) return;
      setState(() => _inhale = false);
      tts.speak('calm.exhale'.tr(), language);
      await _move(0);

      if (!mounted || token != _run) return;
      setState(() => _breaths++);
    }
  }

  /// Arrêt : enregistre ce morceau de séance (seulement ce qui n'a pas
  /// encore été enregistré), ramène le ballon à sa taille de départ,
  /// puis applaudit doucement.
  Future<void> _stop() async {
    _run++;
    final startedAt = _startedAt;
    _startedAt = null;
    setState(() {
      _running = false;
      _finished = true;
    });

    final totalStars = _starsFor(_breaths);
    final newBreaths = _breaths - _savedBreaths;
    final newStars = totalStars - _savedStars;
    _savedBreaths = _breaths;
    _savedStars = totalStars;
    if (startedAt != null) {
      unawaited(
        _saveSession(
          DateTime.now().difference(startedAt),
          newBreaths,
          newStars,
        ),
      );
    }

    if (ref.read(settingsProvider).animationsActives) {
      await _controller.animateTo(
        0,
        duration: _backToStart,
        curve: Curves.easeOut,
      );
    } else {
      _controller.value = 0;
    }
    if (!mounted) return;
    // Applaudissements seulement si l'enfant vient de gagner une étoile.
    if (newStars > 0) await _playApplause();
  }

  /// De doux applaudissements, au volume choisi par le parent.
  /// Rien si le son est coupé dans les réglages.
  Future<void> _playApplause() async {
    final settings = ref.read(settingsProvider);
    if (!settings.sonActive) return;
    final player = AudioPlayer();
    try {
      await player.setAsset(_applause);
      await player.setVolume(settings.volume);
      await player.play();
    } catch (error) {
      debugPrint('Applaudissements impossibles : $error');
    } finally {
      await player.dispose();
    }
  }

  /// Étoiles gagnées selon le nombre de respirations complètes.
  static int _starsFor(int breaths) {
    if (breaths >= 10) return 3;
    if (breaths >= 6) return 2;
    if (breaths >= 3) return 1;
    return 0;
  }

  /// Enregistre la séance dans les progrès (type « calme ») : sa durée, le
  /// nombre de respirations (score) et les étoiles gagnées. Un appui par
  /// erreur (moins de 5 s) ne compte pas. Hors ligne, [ProgressRepository]
  /// la garde et l'envoie plus tard.
  Future<void> _saveSession(Duration duration, int breaths, int stars) async {
    if (duration.inSeconds < 5) return;
    final repository = ref.read(progressRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    try {
      await repository.record(
        childId: child.id,
        type: 'calme',
        name: 'respiration',
        stars: stars,
        score: breaths,
        duration: duration,
      );
    } catch (error) {
      debugPrint('Séance de respiration non enregistrée : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = Theme.of(context).colorScheme.primary;
    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );

    final word = _running
        ? (_inhale ? 'calm.inhale'.tr() : 'calm.exhale'.tr())
        : _finished
        ? 'calm.finished'.tr()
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
                    // Décor : TalkBack lit le mot « Inspire / Expire » dessous.
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _BreathPainter(_controller, color),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Hauteur minimale (pas fixe) : à 150 %, le mot n'est pas
              // coupé. TalkBack annonce « Inspire » / « Expire » à chaque
              // changement (liveRegion).
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    word,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                ),
              ),
              if (_running || _finished)
                Text(
                  'calm.breaths_count'.tr(args: ['$_breaths']),
                  style: textTheme.titleMedium,
                ),
              if (_finished) ...[
                const SizedBox(height: 12),
                _ApplauseBar(stars: _starsFor(_breaths), animate: animations),
              ],
              const SizedBox(height: 16),
              if (_finished)
                // Après « Arrêter » : recommencer à 0, ou continuer.
                Row(
                  children: [
                    Expanded(
                      child: BigButton(
                        label: 'calm.restart'.tr(),
                        icon: Icons.replay,
                        onPressed: _start,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: BigButton(
                        label: 'calm.continue'.tr(),
                        icon: Icons.play_arrow,
                        onPressed: () => _start(fresh: false),
                      ),
                    ),
                  ],
                )
              else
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

/// Petite barre de fin de séance : des mains qui applaudissent et les
/// étoiles gagnées (les mêmes que celles enregistrées dans les progrès).
/// Elle apparaît en douceur ; animations coupées : tout de suite.
class _ApplauseBar extends StatelessWidget {
  const _ApplauseBar({required this.stars, required this.animate});

  final int stars;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onColor = theme.colorScheme.onPrimaryContainer;

    final bar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: Text('👏', style: TextStyle(fontSize: 36)),
          ),
          const SizedBox(width: 16),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'calm.stars_won'.tr(args: ['$stars']),
                style: theme.textTheme.titleMedium?.copyWith(color: onColor),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 32,
                      color: i < stars
                          ? Colors.amber
                          : theme.colorScheme.outline,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    if (!animate) return bar;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
      ),
      child: bar,
    );
  }
}
