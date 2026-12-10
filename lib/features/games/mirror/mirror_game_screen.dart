import 'dart:async';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../../core/widgets/empty_state.dart';
import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_rules.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../widgets/game_widgets.dart';
import 'face_watcher.dart';
import 'mirror_face.dart';

/// Les défis du miroir, rangés par niveau. La caméra vérifie chacun : il
/// faut vraiment faire la tête demandée (rien à toucher pour « réussir »).
///
/// Niveau 1 : une seule chose à faire (sourire, fermer les yeux…).
/// Niveau 2 : des émotions qui demandent deux choses à la fois.
/// Niveau 3 : des expressions plus fines (clin d'œil, bâillement…).
enum MirrorChallenge {
  smile(1, FaceLook(mouth: MouthLook.smile)),
  closedEyes(1, FaceLook(leftEye: EyeLook.closed, rightEye: EyeLook.closed)),
  openMouth(1, FaceLook(mouth: MouthLook.wide)),
  calm(1, FaceLook()),

  happy(2, FaceLook(mouth: MouthLook.bigSmile)),
  surprised(
    2,
    FaceLook(
      leftEye: EyeLook.wide,
      rightEye: EyeLook.wide,
      mouth: MouthLook.oh,
      brows: BrowLook.raised,
    ),
  ),
  sleepy(
    2,
    FaceLook(
      leftEye: EyeLook.closed,
      rightEye: EyeLook.closed,
      tilt: 0.3,
      sleepy: true,
    ),
  ),
  curious(
    2,
    FaceLook(mouth: MouthLook.smile, brows: BrowLook.raised, tilt: -0.32),
  ),

  wink(3, FaceLook(rightEye: EyeLook.closed, mouth: MouthLook.smile)),
  yawn(
    3,
    FaceLook(
      leftEye: EyeLook.closed,
      rightEye: EyeLook.closed,
      mouth: MouthLook.wide,
    ),
  ),
  sad(3, FaceLook(mouth: MouthLook.frown, brows: BrowLook.sad)),
  angry(
    3,
    FaceLook(
      leftEye: EyeLook.squint,
      rightEye: EyeLook.squint,
      mouth: MouthLook.flat,
      brows: BrowLook.angry,
    ),
  ),
  smileClosedEyes(
    3,
    FaceLook(
      leftEye: EyeLook.closed,
      rightEye: EyeLook.closed,
      mouth: MouthLook.bigSmile,
    ),
  );

  const MirrorChallenge(this.level, this.look);

  /// Niveau où ce défi apparaît.
  final int level;

  /// Le visage dessiné à imiter.
  final FaceLook look;

  /// Identifiant des consignes (module `games`, `mirror.challenges`).
  String get id => switch (this) {
    smile => 'smile',
    closedEyes => 'closed_eyes',
    openMouth => 'open_mouth',
    calm => 'calm',
    happy => 'happy',
    surprised => 'surprised',
    sleepy => 'sleepy',
    curious => 'curious',
    wink => 'wink',
    yawn => 'yawn',
    sad => 'sad',
    angry => 'angry',
    smileClosedEyes => 'smile_closed_eyes',
  };

  /// Nombre de façons de dire la consigne.
  static const int variants = 2;

  /// Clé de la consigne [variant] (0 ou 1).
  String instructionKey(int variant) =>
      'mirror.challenges.$id${variant == 0 ? '' : '_2'}';

  /// Le visage [reading] réussit-il le défi ? Une valeur que la caméra n'a
  /// pas pu lire compte comme « pas réussi ».
  bool matches(FaceReading reading) {
    final smiling = reading.smiling ?? -1;
    final left = reading.leftEyeOpen ?? -1;
    final right = reading.rightEyeOpen ?? -1;
    final mouth = reading.mouthOpen ?? -1;
    final corners = reading.mouthCornersDown;
    final tilt = (reading.headTilt ?? 0).abs();
    final pitch = reading.headPitch ?? 0;

    bool eyesBelow(double limit) =>
        left >= 0 && right >= 0 && left < limit && right < limit;
    final eyesOpen = left > 0.5 && right > 0.5;
    final notSmiling = smiling >= 0 && smiling < 0.3;
    final mouthClosed = mouth >= 0 && mouth < 0.04;

    return switch (this) {
      smile => smiling > 0.7,
      closedEyes => eyesBelow(0.25),
      openMouth => mouth > 0.07,
      calm => notSmiling && eyesOpen && mouthClosed,
      happy => smiling > 0.85 && eyesOpen,
      surprised => left > 0.8 && right > 0.8 && mouth > 0.05 && notSmiling,
      sleepy => eyesBelow(0.3) && tilt > 12,
      curious => tilt > 15 && eyesOpen,
      wink =>
        (left >= 0 && left < 0.25 && right > 0.6) ||
            (right >= 0 && right < 0.25 && left > 0.6),
      yawn => mouth > 0.11 && eyesBelow(0.5),
      sad =>
        smiling >= 0 &&
            smiling < 0.2 &&
            mouthClosed &&
            ((corners != null && corners > 0.015) || pitch < -12),
      angry =>
        smiling >= 0 &&
            smiling < 0.2 &&
            mouthClosed &&
            left >= 0.1 &&
            left < 0.7 &&
            right >= 0.1 &&
            right < 0.7,
      smileClosedEyes => smiling > 0.6 && eyesBelow(0.3),
    };
  }
}

/// Un défi d'une partie : l'expression et la façon de la demander.
typedef MirrorStep = ({MirrorChallenge challenge, int variant});

/// Nombre de défis par partie : 4, 5 puis 6.
int mirrorCountForLevel(int level) => 3 + level.clamp(1, GameRules.maxLevel);

/// Temps à tenir l'expression : plus long à chaque niveau.
Duration mirrorHoldForLevel(int level) => Duration(
  milliseconds: 300 + 400 * (level.clamp(1, GameRules.maxLevel) - 1),
);

/// Tire les défis d'une partie, dans le désordre et sans doublon : surtout
/// ceux du niveau joué, plus deux du niveau d'avant pour commencer en
/// douceur.
List<MirrorStep> buildMirrorChallenges({
  required int level,
  required Random random,
}) {
  final played = level.clamp(1, GameRules.maxLevel);
  List<MirrorChallenge> of(int l) => [
    for (final c in MirrorChallenge.values)
      if (c.level == l) c,
  ]..shuffle(random);

  final count = mirrorCountForLevel(played);
  final picked = [...of(played).take(played == 1 ? count : count - 2)];
  if (played > 1) picked.addAll(of(played - 1).take(count - picked.length));
  picked.shuffle(random);
  return [
    for (final c in picked)
      (challenge: c, variant: random.nextInt(MirrorChallenge.variants)),
  ];
}

/// Miroir des émotions : à gauche le visage à imiter, à droite la caméra
/// de face comme un miroir. La caméra vérifie l'expression ; quand elle est
/// tenue assez longtemps, le cadre devient vert et la voix dit « Bravo ».
///
/// Le jeu a besoin de la caméra : sans elle (coupée par le parent, refusée,
/// absente), un message l'explique. Bloqué sur un défi, l'enfant peut le
/// passer au bout d'un moment : il ne compte pas comme réussi.
class MirrorGameScreen extends ConsumerStatefulWidget {
  const MirrorGameScreen({
    super.key,
    required this.level,
    required this.challenges,
    required this.strings,
    required this.onReplay,
    required this.onBack,
  });

  final int level;

  /// Les défis de la partie (voir [buildMirrorChallenges]).
  final List<MirrorStep> challenges;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  ConsumerState<MirrorGameScreen> createState() => _MirrorGameScreenState();
}

class _MirrorGameScreenState extends ConsumerState<MirrorGameScreen>
    with WidgetsBindingObserver {
  /// Après ce temps sans réussir, « Passer » apparaît : l'enfant n'est
  /// jamais bloqué, mais le défi passé ne compte pas.
  static const Duration _skipAfter = Duration(seconds: 15);
  static const Duration _bravoPause = Duration(milliseconds: 1800);

  final Stopwatch _stopwatch = Stopwatch()..start();
  final Random _random = Random();

  FaceWatcher? _watcher;
  CameraProblem? _problem;
  bool _opening = false;
  bool _started = false;

  int _index = 0;
  int _score = 0;
  bool _success = false;
  bool _faceSeen = true;
  DateTime? _holdStart;
  double _hold = 0;
  bool _canSkip = false;
  Timer? _skipTimer;
  Timer? _nextTimer;
  String? _praise;
  GameResult? _result;

  MirrorStep get _step => widget.challenges[_index];
  MirrorChallenge get _challenge => _step.challenge;
  String get _language => widget.strings.language;
  String get _instruction =>
      widget.strings.get(_challenge.instructionKey(_step.variant));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _skipTimer?.cancel();
    _nextTimer?.cancel();
    unawaited(_watcher?.close());
    super.dispose();
  }

  /// L'app passe en arrière-plan : la caméra est fermée tout de suite, et
  /// rouverte au retour.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final watcher = _watcher;
      _watcher = null;
      unawaited(watcher?.close());
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _watcher == null) {
      _openCamera();
    }
  }

  Future<void> _openCamera() async {
    if (_opening || _result != null) return;
    if (!ref.read(settingsProvider).cameraMiroir) {
      setState(() => _problem = CameraProblem.off);
      return;
    }
    // Sans analyse du visage (navigateur, ordinateur), le jeu ne peut
    // rien vérifier.
    if (!FaceWatcher.detectionSupported) {
      setState(() => _problem = CameraProblem.unavailable);
      return;
    }
    _opening = true;
    final watcher = FaceWatcher(onReading: _onReading);
    final problem = await watcher.open();
    _opening = false;
    if (!mounted) {
      await watcher.close();
      return;
    }
    setState(() {
      _problem = problem;
      _watcher = problem == null ? watcher : null;
    });
    if (problem != null) {
      await watcher.close();
    } else if (!_started) {
      // Le premier défi commence quand la caméra est prête.
      _started = true;
      _startChallenge();
    }
  }

  void _startChallenge() {
    _skipTimer?.cancel();
    _skipTimer = Timer(_skipAfter, () {
      if (mounted) setState(() => _canSkip = true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  void _speakInstruction() {
    if (!mounted || _result != null || _problem != null) return;
    ref.read(ttsServiceProvider).speak(_instruction, _language);
  }

  void _onReading(FaceReading? reading) {
    if (!mounted || _success || _result != null) return;
    final seen = reading != null;
    if (reading == null || !_challenge.matches(reading)) {
      if (_holdStart != null || _faceSeen != seen || _hold != 0) {
        setState(() {
          _holdStart = null;
          _hold = 0;
          _faceSeen = seen;
        });
      }
      return;
    }
    final start = _holdStart ??= DateTime.now();
    final hold = mirrorHoldForLevel(widget.level);
    final progress =
        DateTime.now().difference(start).inMilliseconds / hold.inMilliseconds;
    setState(() {
      _faceSeen = true;
      _hold = progress.clamp(0, 1);
    });
    if (progress >= 1) _succeed();
  }

  void _succeed() {
    if (_success) return;
    _skipTimer?.cancel();
    _score++;
    unawaited(ref.read(voicePlayerProvider).playSuccess());
    final praise = widget.strings.praise(_random, previous: _praise);
    setState(() {
      _success = true;
      _praise = praise;
      _hold = 1;
    });
    ref.read(ttsServiceProvider).speak(praise, _language);
    _nextTimer = Timer(_bravoPause, _next);
  }

  void _next() {
    if (!mounted) return;
    _skipTimer?.cancel();
    if (_index + 1 >= widget.challenges.length) {
      unawaited(_finish());
      return;
    }
    setState(() {
      _index++;
      _success = false;
      _holdStart = null;
      _hold = 0;
      _canSkip = false;
    });
    _startChallenge();
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    _skipTimer?.cancel();
    final watcher = _watcher;
    _watcher = null;
    unawaited(watcher?.close());
    final result = await finishGame(
      ref,
      game: GameType.mirror,
      level: widget.level,
      score: _score,
      total: widget.challenges.length,
      duration: _stopwatch.elapsed,
    );
    if (!mounted) return;
    setState(() => _result = result);
    unawaited(ref.read(voicePlayerProvider).playApplause());
    await showNewStickers(context, result.newStickers);
  }

  Future<void> _pause() async {
    _stopwatch.stop();
    final quit = await showPauseDialog(context);
    if (!mounted) return;
    if (quit) {
      _nextTimer?.cancel();
      await ref.read(voicePlayerProvider).stop();
      widget.onBack();
    } else {
      _stopwatch.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result != null) {
      return Scaffold(
        backgroundColor: trainBackground(context),
        body: SafeArea(
          child: GameEndView(
            result: result,
            onReplay: widget.onReplay,
            onBack: widget.onBack,
          ),
        ),
      );
    }

    // Pas de caméra : le jeu ne peut pas voir le visage.
    final problem = _problem;
    if (problem != null) {
      return TrainPage(
        title: GameType.mirror.titleKey.tr(),
        onBack: widget.onBack,
        child: EmptyState(
          icon: problem == CameraProblem.off
              ? Icons.no_photography_rounded
              : Icons.videocam_off_rounded,
          message: widget.strings.get(switch (problem) {
            CameraProblem.off => 'mirror.camera_off',
            CameraProblem.denied => 'mirror.camera_denied',
            CameraProblem.unavailable => 'mirror.camera_unavailable',
          }),
        ),
      );
    }

    final count = widget.challenges.length;
    return GameStage(
      progress: (_index + (_success ? 1 : 0)) / count,
      onPause: _pause,
      onListen: _speakInstruction,
      instruction: _success ? (_praise ?? '') : _instruction,
      hint: !_success && _watcher != null && !_faceSeen
          ? widget.strings.get('mirror.show_face')
          : null,
      language: _language,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > constraints.maxHeight;
                  final parts = [
                    Expanded(child: _picture()),
                    SizedBox(width: wide ? 16 : 0, height: wide ? 0 : 16),
                    Expanded(child: _mirror()),
                  ];
                  return wide ? Row(children: parts) : Column(children: parts);
                },
              ),
            ),
            if (_canSkip && !_success) ...[
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: _next,
                icon: const Icon(Icons.skip_next_rounded),
                label: Text(widget.strings.get('mirror.skip')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _picture() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: trainCard(),
      child: Center(
        child: ExcludeSemantics(child: MirrorFace(look: _challenge.look)),
      ),
    );
  }

  Widget _mirror() {
    final settings = ref.watch(settingsProvider);
    final controller = _watcher?.controller;
    final color = _success
        ? Colors.green
        : _hold > 0
        ? TrainColors.star
        : TrainColors.violetLight;

    final Widget view = controller != null && controller.value.isInitialized
        ? _preview(controller)
        : const ColoredBox(
            color: TrainColors.violetPale,
            child: Center(child: CircularProgressIndicator(strokeWidth: 3)),
          );

    return Semantics(
      label: widget.strings.get('mirror.mirror'),
      child: AnimatedContainer(
        duration: settings.duration(const Duration(milliseconds: 250)),
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: trainCard().copyWith(
          border: Border.all(color: color, width: _success ? 8 : 5),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            view,
            if (!_success)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _hold,
                    minHeight: 10,
                    color: TrainColors.star,
                    backgroundColor: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ),
            if (_success)
              const Center(
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 96,
                  color: Colors.green,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// La caméra remplit le cadre, sans être déformée.
  Widget _preview(CameraController controller) {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final ratio = controller.value.aspectRatio;
    final aspect = portrait ? 1 / ratio : ratio;
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: 400,
        height: 400 / aspect,
        child: CameraPreview(controller),
      ),
    );
  }
}
