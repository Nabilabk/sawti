import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../settings/settings_provider.dart';
import 'number_listener.dart';

/// Les deux façons de compter.
enum _CountMode {
  /// Les nombres défilent tout seuls, lentement.
  auto,

  /// L'enfant répète chaque nombre (avec sa voix 🎤, ou « Suivant »).
  repeat,
}

/// Ce que l'app a compris après que l'enfant a parlé.
enum _Feedback { bravo, retry, goodTry }

/// Compte de 1 à 10 avec des moutons : à chaque nombre, un mouton saute la
/// barrière, la nuit, avec son numéro sur la laine. Le nombre est dit
/// doucement (si le son est actif). En mode « Je répète », l'enfant redit
/// le nombre : l'app l'écoute (🎤), dit bravo et applaudit s'il est juste,
/// sinon l'encourage à réessayer. « Suivant » reste toujours possible.
/// À 10 : bravo et applaudissements.
class CountingScreen extends ConsumerStatefulWidget {
  const CountingScreen({super.key});

  @override
  ConsumerState<CountingScreen> createState() => _CountingScreenState();
}

class _CountingScreenState extends ConsumerState<CountingScreen>
    with SingleTickerProviderStateMixin {
  /// Durée d'un saut.
  static const _jump = Duration(milliseconds: 1600);

  /// Temps minimal entre deux nombres en mode automatique (saut compris).
  static const _step = Duration(milliseconds: 3000);

  /// Essais de voix avant de passer quand même au nombre suivant.
  static const _maxTries = 2;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _jump,
    value: 1,
  );

  _CountMode _mode = _CountMode.auto;
  int _n = 0;
  bool _running = false;
  bool _finished = false;
  bool _paused = false;

  /// L'appareil sait reconnaître la voix (sinon : seulement « Suivant »).
  /// L'ecouteur, garde dans un champ : ref est interdit dans dispose().
  late final NumberListener _listener;

  bool _micAvailable = false;
  bool _listening = false;
  int _tries = 0;
  _Feedback? _feedback;

  /// En mode « Je répète » : terminé quand on passe au nombre suivant.
  Completer<void>? _next;

  /// Terminé quand on touche « Reprendre ».
  Completer<void>? _resume;

  /// Change à chaque démarrage, arrêt ou fermeture pour arrêter le compte
  /// en cours.
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _listener = ref.read(numberListenerProvider);
    _checkMic();
  }

  /// Demande si la reconnaissance vocale est possible (pour afficher 🎤).
  Future<void> _checkMic() async {
    final available = await _listener.init();
    if (mounted) setState(() => _micAvailable = available);
  }

  @override
  void dispose() {
    _run++;
    _next?.complete();
    _resume?.complete();
    _listener.stop();
    _controller.dispose();
    super.dispose();
  }

  /// Attend la fin de la voix (8 s au plus).
  Future<void> _waitVoice(TtsService tts) =>
      tts.waitUntilDone().timeout(const Duration(seconds: 8), onTimeout: () {});

  /// Attend tant que le comptage est en pause.
  Future<void> _waitIfPaused(int token) async {
    while (_paused && mounted && token == _run) {
      await (_resume ??= Completer<void>()).future;
    }
  }

  /// Attend [duration], sans compter le temps passé en pause.
  Future<void> _sleep(Duration duration, int token) async {
    const tick = Duration(milliseconds: 100);
    var left = duration;
    while (left > Duration.zero) {
      if (!mounted || token != _run) return;
      await _waitIfPaused(token);
      await Future<void>.delayed(tick);
      left -= tick;
    }
  }

  void _togglePause() {
    if (_paused) {
      final resume = _resume;
      _resume = null;
      setState(() => _paused = false);
      resume?.complete();
    } else {
      setState(() => _paused = true);
    }
  }

  /// Arrête le comptage (et le micro) et revient au choix du mode.
  void _stopCounting() {
    _run++;
    _listener.stop();
    _next?.complete();
    _next = null;
    final resume = _resume;
    _resume = null;
    resume?.complete();
    _controller.stop();
    _controller.value = 1;
    setState(() {
      _running = false;
      _paused = false;
      _finished = false;
      _listening = false;
      _feedback = null;
      _n = 0;
    });
  }

  /// Passe au nombre suivant (bouton « Suivant », ou après la voix).
  void _goNext() {
    _listener.stop();
    final next = _next;
    if (next != null && !next.isCompleted) next.complete();
  }

  /// L'enfant touche 🎤 et dit le nombre : on vérifie ce qu'il a dit.
  Future<void> _listen() async {
    final next = _next;
    if (next == null || _listening) return;
    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    final expected = _n;

    setState(() {
      _listening = true;
      _feedback = null;
    });
    final heard = await ref
        .read(numberListenerProvider)
        .listenOnce(language: language, expected: expected);
    if (!mounted || _next != next) return;

    final ok = heard != null && saidNumber(heard, expected, language);
    final tries = _tries + 1;
    final feedback = ok
        ? _Feedback.bravo
        : (tries >= _maxTries ? _Feedback.goodTry : _Feedback.retry);
    setState(() {
      _listening = false;
      _tries = tries;
      _feedback = feedback;
    });

    switch (feedback) {
      case _Feedback.bravo:
        await tts.speak(
          'calm.count_voice_bravo'.tr(args: ['$expected']),
          language,
        );
      case _Feedback.goodTry:
        await tts.speak('calm.count_good_try'.tr(), language);
      case _Feedback.retry:
        await tts.speak('calm.count_try_again'.tr(), language);
    }
    await _waitVoice(tts);
    if (!mounted || _next != next) return;
    // Nombre bien dit : de doux applaudissements avant de continuer.
    if (feedback == _Feedback.bravo) {
      await _playApplause();
      if (!mounted || _next != next) return;
    }
    // Bravo, ou 2 essais : on passe tout seul au nombre suivant.
    if (feedback != _Feedback.retry) _goNext();
  }

  Future<void> _count() async {
    final token = ++_run;
    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    setState(() {
      _running = true;
      _finished = false;
      _paused = false;
      _n = 0;
    });

    for (var i = 1; i <= 10; i++) {
      if (!mounted || token != _run) return;
      // En pause : on attend « Reprendre » avant le nombre suivant.
      await _waitIfPaused(token);
      if (!mounted || token != _run) return;

      setState(() {
        _n = i;
        _tries = 0;
        _feedback = null;
      });
      final start = DateTime.now();
      unawaited(tts.speak('$i', language));

      if (ref.read(settingsProvider).animationsActives) {
        await _controller.forward(from: 0);
      } else {
        // Animations coupées : le mouton est directement de l'autre côté.
        _controller.value = 1;
      }
      await _waitVoice(tts);
      if (!mounted || token != _run) return;

      if (_mode == _CountMode.repeat) {
        // « À toi ! » : l'enfant dit le nombre (🎤) ou touche « Suivant ».
        final next = Completer<void>();
        setState(() => _next = next);
        await next.future;
        if (!mounted || token != _run) return;
        setState(() {
          _next = null;
          _listening = false;
        });
      } else {
        final rest = _step - DateTime.now().difference(start);
        if (rest > Duration.zero) await _sleep(rest, token);
      }
    }
    if (!mounted || token != _run) return;

    setState(() {
      _running = false;
      _finished = true;
    });
    await tts.speak('calm.count_bravo'.tr(), language);
    await _waitVoice(tts);
    if (mounted && token == _run) await _playApplause();
  }

  /// De doux applaudissements, au volume choisi (rien si le son est coupé).
  Future<void> _playApplause() async {
    final settings = ref.read(settingsProvider);
    if (!settings.sonActive) return;
    final player = AudioPlayer();
    try {
      await player.setAsset('assets/sounds/applause.mp3');
      await player.setVolume(settings.volume);
      await player.play();
    } catch (error) {
      debugPrint('Applaudissements impossibles : $error');
    } finally {
      await player.dispose();
    }
  }

  /// Le texte de la bulle « À toi ! », selon ce qui s'est passé.
  String _bubbleText() => switch (_feedback) {
    null =>
      _listening
          ? 'calm.count_listening'.tr()
          : 'calm.count_your_turn'.tr(args: ['$_n']),
    _Feedback.bravo => 'calm.count_voice_bravo'.tr(args: ['$_n']),
    _Feedback.retry => 'calm.count_try_again'.tr(),
    _Feedback.goodTry => 'calm.count_good_try'.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final primary = scheme.primary;
    final next = _next;

    final Widget controls;
    if (next != null) {
      // Mode « Je répète » : bulle, 🎤, « Suivant » et « Arrêter ».
      final bubbleColor = switch (_feedback) {
        _Feedback.bravo => const Color(0xFFDDF3DD),
        _Feedback.retry => const Color(0xFFFFF1C9),
        _ => scheme.primaryContainer,
      };
      controls = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: settings.duration(const Duration(milliseconds: 250)),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_feedback == _Feedback.bravo)
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 8),
                    child: Icon(Icons.check_circle, color: Color(0xFF3E9A5A)),
                  ),
                Flexible(
                  // Annoncé par TalkBack à chaque changement (« Bravo ! »…).
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _bubbleText(),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: _feedback == null
                            ? scheme.onPrimaryContainer
                            : const Color(0xFF2E3A46),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_micAvailable) ...[
            BigButton(
              label: _listening
                  ? 'calm.count_listening'.tr()
                  : 'calm.count_speak'.tr(),
              icon: _listening ? Icons.hearing : Icons.mic,
              onPressed: _listening || _feedback == _Feedback.bravo
                  ? null
                  : _listen,
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              if (_micAvailable)
                OutlinedButton.icon(
                  onPressed: _goNext,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text('calm.count_next'.tr()),
                )
              else
                BigButton(
                  label: 'calm.count_next'.tr(),
                  icon: Icons.arrow_forward,
                  onPressed: _goNext,
                ),
              TextButton.icon(
                onPressed: _stopCounting,
                icon: const Icon(Icons.stop),
                label: Text('calm.stop'.tr()),
              ),
            ],
          ),
        ],
      );
    } else if (_running) {
      // Comptage automatique : « Pause / Reprendre » et « Arrêter ».
      controls = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_paused) ...[
            Text('calm.count_paused'.tr(), style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: BigButton(
                  label: _paused
                      ? 'calm.count_resume'.tr()
                      : 'calm.count_pause'.tr(),
                  icon: _paused ? Icons.play_arrow : Icons.pause,
                  onPressed: _togglePause,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: BigButton(
                  label: 'calm.stop'.tr(),
                  icon: Icons.stop,
                  onPressed: _stopCounting,
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      // Avant de commencer (ou à la fin) : choix du mode et « Commencer ».
      controls = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_finished) ...[
            Text(
              '👏 ${'calm.count_bravo'.tr()}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
          ],
          SegmentedButton<_CountMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: _CountMode.auto,
                icon: const Icon(Icons.autorenew),
                label: Text('calm.count_mode_auto'.tr()),
              ),
              ButtonSegment(
                value: _CountMode.repeat,
                icon: const Icon(Icons.record_voice_over),
                label: Text('calm.count_mode_repeat'.tr()),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (selection) =>
                setState(() => _mode = selection.first),
          ),
          const SizedBox(height: 16),
          BigButton(
            label: _n == 0 ? 'calm.count_start'.tr() : 'calm.count_again'.tr(),
            icon: Icons.play_arrow,
            onPressed: _count,
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('calm.counting'.tr())),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Semantics(
                    label: _n == 0
                        ? null
                        : 'calm.count_sheep'.tr(args: ['$_n']),
                    child: CustomPaint(
                      painter: _SheepScenePainter(
                        progress: _controller,
                        number: _n,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                label: 'calm.count_progress'.tr(args: ['$_n']),
                excludeSemantics: true,
                child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < 10; i++)
                    AnimatedContainer(
                      duration: settings.duration(
                        const Duration(milliseconds: 300),
                      ),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _n
                            ? primary
                            : primary.withValues(alpha: 0.15),
                      ),
                    ),
                ],
              ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: settings.duration(const Duration(milliseconds: 250)),
                child: KeyedSubtree(
                  key: ValueKey('${next != null}-$_running-$_finished'),
                  child: controls,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La scène de nuit : ciel, étoiles, lune, colline, barrière, et le mouton
/// numéro [number] qui saute ([progress] : 0 = départ, 1 = arrivée).
class _SheepScenePainter extends CustomPainter {
  _SheepScenePainter({required this.progress, required this.number})
    : super(repaint: progress);

  final Animation<double> progress;
  final int number;

  /// Étoiles, en fractions de la largeur et de la hauteur.
  static const _stars = [
    Offset(0.08, 0.10),
    Offset(0.22, 0.22),
    Offset(0.35, 0.08),
    Offset(0.48, 0.20),
    Offset(0.60, 0.06),
    Offset(0.15, 0.36),
    Offset(0.42, 0.33),
    Offset(0.70, 0.26),
    Offset(0.93, 0.34),
    Offset(0.95, 0.07),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // Ciel de nuit.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0D1B4C), Color(0xFF3A4E9C)],
        ).createShader(rect),
    );

    // Étoiles.
    final star = Paint()..color = const Color(0xFFFFE9A3);
    for (final s in _stars) {
      canvas.drawCircle(Offset(s.dx * w, s.dy * h), 2.5, star);
    }

    // Croissant de lune.
    final r = h * 0.09;
    final c = Offset(w * 0.82, h * 0.17);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.45, -r * 0.2),
          radius: r * 0.85,
        ),
      ),
    );
    canvas.drawPath(moon, Paint()..color = const Color(0xFFFFD65C));

    // Colline : courbe de (0, ground) à (w, ground), sommet au milieu.
    final ground = h * 0.74;
    final top = h * 0.60;
    final hill = Path()
      ..moveTo(0, ground)
      ..quadraticBezierTo(w / 2, top, w, ground)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8CCB5E), Color(0xFF4E9A45)],
        ).createShader(Rect.fromLTWH(0, top, w, h - top)),
    );

    // Hauteur de la colline à la position u (0 = gauche, 1 = droite).
    double hillY(double u) => ground - 2 * u * (1 - u) * (ground - top);

    // Taille du mouton, selon l'écran.
    final s = (w * 0.2).clamp(40.0, h * 0.28);

    // Barrière en bois, au sommet de la colline.
    final fenceBase = hillY(0.5);
    final fenceHeight = s * 0.55;
    final wood = Paint()
      ..color = const Color(0xFF9A6A3A)
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    final left = w / 2 - s * 0.35;
    final right = w / 2 + s * 0.35;
    for (final x in [left, w / 2, right]) {
      canvas.drawLine(
        Offset(x, fenceBase),
        Offset(x, fenceBase - fenceHeight),
        wood,
      );
    }
    for (final k in [0.85, 0.45]) {
      final y = fenceBase - fenceHeight * k;
      canvas.drawLine(Offset(left, y), Offset(right, y), wood);
    }

    if (number == 0) return;

    // Le mouton saute de gauche à droite, en arc au-dessus de la barrière.
    final t = progress.value;
    final u = 0.18 + 0.64 * t;
    final jump = fenceHeight + s * 0.35;
    final feet = Offset(u * w, hillY(u) - 4 * t * (1 - t) * jump);
    _drawSheep(canvas, feet, s);
  }

  /// Un mouton tourné vers la droite, pieds en [feet], de taille [s].
  void _drawSheep(Canvas canvas, Offset feet, double s) {
    final body = feet - Offset(0, s * 0.42);

    // Pattes.
    final leg = Paint()
      ..color = const Color(0xFF3B3B3B)
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    for (final dx in [-0.25, -0.1, 0.12, 0.27]) {
      canvas.drawLine(
        body + Offset(dx * s, s * 0.15),
        Offset(body.dx + dx * s, feet.dy),
        leg,
      );
    }

    // Laine : des ronds blancs, avec un léger contour gris.
    const puffs = [
      Offset(-0.28, 0),
      Offset(-0.1, -0.13),
      Offset(0.1, -0.13),
      Offset(0.26, 0),
      Offset(-0.15, 0.1),
      Offset(0.12, 0.1),
      Offset(0, 0),
    ];
    final outline = Paint()..color = const Color(0xFFCBD3DE);
    final wool = Paint()..color = Colors.white;
    for (final p in puffs) {
      canvas.drawCircle(body + p * s, s * 0.22, outline);
    }
    for (final p in puffs) {
      canvas.drawCircle(body + p * s, s * 0.2, wool);
    }

    // Tête, oreille et œil.
    final head = body + Offset(s * 0.42, -s * 0.08);
    canvas.drawOval(
      Rect.fromCenter(
        center: head + Offset(-s * 0.08, -s * 0.08),
        width: s * 0.14,
        height: s * 0.09,
      ),
      Paint()..color = const Color(0xFFE8A9A0),
    );
    canvas.drawOval(
      Rect.fromCenter(center: head, width: s * 0.3, height: s * 0.24),
      Paint()..color = const Color(0xFFF6D5C3),
    );
    canvas.drawCircle(
      head + Offset(s * 0.05, -s * 0.03),
      s * 0.025,
      Paint()..color = const Color(0xFF2E3A46),
    );

    // Le numéro sur la laine.
    final text = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          fontSize: s * 0.32,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF1F3B57),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, body - Offset(text.width / 2, text.height / 2));
  }

  @override
  bool shouldRepaint(_SheepScenePainter old) => old.number != number;
}
