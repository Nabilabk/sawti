import 'dart:async';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pictogram_image.dart';
import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../../core/widgets/pop_on_tap.dart';
import '../../../data/models/pictogram.dart';
import '../../../data/seed/scenes.dart';
import '../../boards/train_page.dart';
import '../../communication/sentence_state.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_rules.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../widgets/game_widgets.dart';
import 'scene_painter.dart';

/// Objets à trouver : 3, 5 puis 8 selon le niveau.
/// Ce qui change d'un niveau à l'autre de « Cherche et trouve ».
///
/// * Niveau 1, facile : 3 objets, peu d'objets dans la scène, grands et
///   éclairés ; l'image de l'objet est montrée ; l'indice montre l'objet.
/// * Niveau 2, moyen : 5 objets, toute la scène ; l'image est montrée ;
///   l'indice éclaire d'abord la zone, puis l'objet.
/// * Niveau 3, difficile : 8 objets, plus petits et un peu de travers ;
///   seulement le mot ; l'indice n'éclaire que la zone.
class SeekLevel {
  const SeekLevel({
    required this.count,
    required this.extras,
    required this.scale,
    required this.halo,
    required this.picture,
    required this.hintSteps,
    required this.tilt,
    required this.guideDelay,
  });

  /// Objets à trouver.
  final int count;

  /// Autres objets montrés dans la scène (`null` : tous).
  final int? extras;

  /// Taille des objets (1 : taille normale).
  final double scale;

  /// Halo clair derrière chaque objet.
  final bool halo;

  /// L'image de l'objet à trouver est montrée en bas.
  final bool picture;

  /// Ce que l'indice peut montrer : 1 = la zone seulement, 2 = la zone
  /// puis l'objet. Au niveau 1, l'indice montre tout de suite l'objet.
  final int hintSteps;

  /// Les objets sont un peu penchés (en radians, au plus).
  final double tilt;

  /// La main de la mascotte vient aider au bout de ce temps.
  final Duration guideDelay;
}

/// Les règles du niveau [level].
SeekLevel seekLevel(int level) => switch (level.clamp(1, GameRules.maxLevel)) {
  1 => const SeekLevel(
    count: 3,
    extras: 2,
    scale: 1.25,
    halo: true,
    picture: true,
    hintSteps: 2,
    tilt: 0,
    guideDelay: Duration(seconds: 6),
  ),
  2 => const SeekLevel(
    count: 5,
    extras: null,
    scale: 1,
    halo: false,
    picture: true,
    hintSteps: 2,
    tilt: 0,
    guideDelay: Duration(seconds: 10),
  ),
  _ => const SeekLevel(
    count: 8,
    extras: null,
    scale: 0.82,
    halo: false,
    picture: false,
    hintSteps: 1,
    tilt: 0.25,
    guideDelay: Duration(seconds: 20),
  ),
};

/// Nombre d'objets à trouver : 3, 5 puis 8.
int seekCountForLevel(int level) => seekLevel(level).count;

/// Les objets montrés dans la scène : tous, ou (niveau 1) les objets à
/// trouver et quelques autres, toujours les mêmes pour une partie.
List<SceneObject> seekVisibleObjects({
  required SearchScene scene,
  required List<SceneObject> targets,
  required int level,
}) {
  final extras = seekLevel(level).extras;
  if (extras == null) return scene.objects;
  final others = [
    for (final o in scene.objects)
      if (!targets.contains(o)) o,
  ]..shuffle(Random(targets.map((o) => o.id).join().hashCode));
  final shown = {...targets, ...others.take(extras)};
  return [
    for (final o in scene.objects)
      if (shown.contains(o)) o,
  ];
}

/// Les objets à trouver dans [scene], dans l'ordre où ils sont demandés.
List<SceneObject> buildSeekTargets({
  required SearchScene scene,
  required int level,
  required Random random,
}) {
  final count = min(seekCountForLevel(level), scene.objects.length);
  return ([...scene.objects]..shuffle(random)).take(count).toList();
}

/// Choix de la scène : cuisine, chambre, parc, classe ou salle de bain.
///
/// En haut, le niveau : combien d'objets chercher (3, 5 ou 8). Comme dans
/// le menu des jeux, un niveau pas encore débloqué porte un cadenas.
class ScenePicker extends ConsumerWidget {
  const ScenePicker({
    super.key,
    required this.level,
    required this.unlocked,
    required this.onLevel,
    required this.onPick,
    required this.onBack,
  });

  /// Niveau choisi.
  final int level;

  /// Plus haut niveau débloqué.
  final int unlocked;
  final ValueChanged<int> onLevel;
  final ValueChanged<SearchScene> onPick;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TrainPage(
      title: GameType.seekFind.titleKey.tr(),
      bubble: 'games.seek.choose'.tr(),
      onBack: onBack,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: _SeekLevels(
              level: level,
              unlocked: unlocked,
              onLevel: onLevel,
            ),
          ),
          Expanded(child: _grid(dark)),
        ],
      ),
    );
  }

  Widget _grid(bool dark) {
    return LayoutBuilder(
      builder: (context, constraints) => GridView.count(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        crossAxisCount: constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 520
            ? 2
            : 1,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 1.15,
        children: [
          for (final scene in searchScenes)
            Semantics(
              button: true,
              label: 'games.${scene.titleKey}'.tr(),
              child: PopOnTap(
                scale: 1.03,
                child: GestureDetector(
                  onTap: () => onPick(scene),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: trainCard(),
                    child: Column(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox.expand(
                              child: CustomPaint(
                                painter: ScenePainter(scene.kind, dark: dark),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ExcludeSemantics(
                          child: Text(
                            'games.${scene.titleKey}'.tr(),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: TrainColors.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Les niveaux de « Cherche et trouve » : le numéro et le nombre d'objets.
class _SeekLevels extends StatelessWidget {
  const _SeekLevels({
    required this.level,
    required this.unlocked,
    required this.onLevel,
  });

  final int level;
  final int unlocked;
  final ValueChanged<int> onLevel;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w800);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var l = 1; l <= GameRules.maxLevel; l++)
          _levelChip(context, l, style),
      ],
    );
  }

  Widget _levelChip(BuildContext context, int l, TextStyle? style) {
    final open = l <= unlocked;
    final selected = l == level;
    final objects =
        '${'games.seek.levels.$l'.tr()} · ${'games.seek.objects'.tr(namedArgs: {'count': '${seekCountForLevel(l)}'})}';
    final label = open
        ? '${'games.level'.tr(namedArgs: {'level': '$l'})}, $objects'
        : 'games.level_locked'.tr(namedArgs: {'level': '$l'});
    return Semantics(
      button: open,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: PopOnTap(
        scale: 1.05,
        child: Material(
          color: selected ? TrainColors.violet : Colors.white,
          shape: StadiumBorder(
            side: BorderSide(
              color: open ? TrainColors.violet : TrainColors.violetLight,
              width: 2,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: open ? () => onLevel(l) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!open) ...[
                    const Icon(
                      Icons.lock_rounded,
                      size: 20,
                      color: TrainColors.violetLight,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    objects,
                    style: style?.copyWith(
                      color: selected
                          ? Colors.white
                          : open
                          ? TrainColors.ink
                          : TrainColors.violetLight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// « Cherche et trouve » : la voix demande « Trouve la pomme » ; l'objet
/// trouvé s'entoure d'un cercle doux. Bouton « Indice » : la zone clignote
/// doucement. Chaque objet trouvé peut s'ajouter à la phrase de « Parler ».
class SeekFindScreen extends ConsumerStatefulWidget {
  const SeekFindScreen({
    super.key,
    required this.level,
    required this.scene,
    required this.targets,
    required this.strings,
    required this.onReplay,
    required this.onBack,
  });

  final int level;
  final SearchScene scene;
  final List<SceneObject> targets;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  ConsumerState<SeekFindScreen> createState() => _SeekFindScreenState();
}

class _SeekFindScreenState extends ConsumerState<SeekFindScreen> {
  static const Duration _bravoPause = Duration(milliseconds: 1400);

  final Stopwatch _stopwatch = Stopwatch()..start();
  final Random _random = Random();
  final Map<String, GlobalKey> _keys = {};

  int _index = 0;
  int _score = 0;
  bool _firstTry = true;
  bool _justFound = false;

  /// Objets trouvés, dans l'ordre.
  final List<SceneObject> _found = [];

  /// L'indice, en deux temps : 1 = la zone autour de l'objet s'éclaire,
  /// 2 = l'objet lui-même clignote. L'enfant cherche encore un peu avant
  /// d'avoir la réponse.
  int _hintStep = 0;

  /// Change à chaque appui sur « Indice » (relance le clignotement).
  int _hint = 0;
  String? _hintText;
  String? _praise;
  Timer? _timer;
  GameResult? _result;

  late final SeekLevel _rules = seekLevel(widget.level);
  late final List<SceneObject> _visible = seekVisibleObjects(
    scene: widget.scene,
    targets: widget.targets,
    level: widget.level,
  );

  SceneObject get _target => widget.targets[_index];
  String get _language => widget.strings.language;
  String get _instruction =>
      widget.strings.get('seek.find', {'name': _target.name(_language)});

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precachePictograms(context, [
      for (final object in widget.scene.objects) object.image,
    ]);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _speakInstruction() {
    if (!mounted || _result != null) return;
    ref.read(ttsServiceProvider).speak(_instruction, _language);
  }

  void _onTap(SceneObject object) {
    if (_justFound || _result != null) return;
    if (_found.contains(object)) {
      ref.read(ttsServiceProvider).speak(object.name(_language), _language);
      return;
    }
    if (object != _target) {
      // Pas de son d'erreur : la voix dit ce que c'est, et redemande.
      final text = widget.strings.get('seek.not_this', {
        'name': object.name(_language),
        'target': _target.name(_language),
      });
      setState(() {
        _firstTry = false;
        _hintText = text;
      });
      ref.read(ttsServiceProvider).speak(text, _language);
      return;
    }
    if (_firstTry) _score++;
    unawaited(ref.read(voicePlayerProvider).playSuccess());
    final praise = widget.strings.praise(_random, previous: _praise);
    setState(() {
      _found.add(object);
      _justFound = true;
      _hintStep = 0;
      _hintText = null;
      _praise = praise;
    });
    ref.read(ttsServiceProvider).speak(praise, _language);
    _timer = Timer(_bravoPause, _next);
  }

  void _next() {
    if (!mounted) return;
    if (_index + 1 >= widget.targets.length) {
      unawaited(_finish());
      return;
    }
    setState(() {
      _index++;
      _firstTry = true;
      _justFound = false;
    });
    _speakInstruction();
  }

  void _showHint() {
    if (_justFound) return;
    setState(() {
      _hint++;
      // Niveau 1 : l'objet tout de suite. Niveau 3 : la zone seulement.
      _hintStep = widget.level == 1 ? 2 : min(_hintStep + 1, _rules.hintSteps);
      _firstTry = false;
    });
  }

  /// Ajoute l'objet à la phrase de « Parler » (le pictogramme de l'enfant
  /// s'il a le même).
  void _addToSentence(SceneObject object) {
    final own = ref.read(allPictogramsProvider);
    final id = object.pictogramId;
    final Pictogram pictogram = id == null
        ? object.toPictogram()
        : own.firstWhere((p) => p.id == id, orElse: object.toPictogram);
    final added = ref.read(sentenceProvider.notifier).add(pictogram);
    ref.read(voicePlayerProvider).speakPictogram(pictogram, _language);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          added ? 'games.seek.added'.tr() : 'games.seek.sentence_full'.tr(),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    final result = await finishGame(
      ref,
      game: GameType.seekFind,
      level: widget.level,
      score: _score,
      total: widget.targets.length,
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
      _timer?.cancel();
      await ref.read(voicePlayerProvider).stop();
      widget.onBack();
    } else {
      _stopwatch.start();
    }
  }

  /// La main de la mascotte touche l'objet demandé (seulement après 10 s
  /// sans rien toucher : c'est une aide, pas la réponse).
  GuideDemo? _guide() {
    if (_justFound || _result != null) return null;
    final key = _keys[_target.id];
    final rect = key == null ? null : globalRectOf(key);
    return rect == null ? null : GuideDemo.tap(rect);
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GameStage(
      progress: (_index + (_justFound ? 1 : 0)) / widget.targets.length,
      onPause: _pause,
      onListen: _speakInstruction,
      instruction: _justFound ? (_praise ?? '') : _instruction,
      hint: _hintText,
      language: _language,
      guide: _guide,
      guideFirstDelay: _rules.guideDelay,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: sceneAspectRatio,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: ScenePainter(
                                  widget.scene.kind,
                                  dark: dark,
                                ),
                              ),
                            ),
                            if (_hintStep == 1 && !_justFound) _hintZone(w, h),
                            for (final object in _visible)
                              _positioned(object, w, h),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  /// Premier indice : une grande zone douce s'éclaire autour de l'objet,
  /// sans être centrée dessus (l'enfant cherche encore un peu).
  Widget _hintZone(double w, double h) {
    final target = _target;
    final radius = target.size * w * 1.7;
    // Décalage toujours le même pour un objet donné.
    final angle = (target.id.hashCode % 360) * pi / 180;
    final shift = target.size * w * 0.55;
    final cx = (target.x * w + cos(angle) * shift).clamp(
      radius * 0.6,
      w - radius * 0.6,
    );
    final cy = (target.y * h + sin(angle) * shift).clamp(
      radius * 0.6,
      h - radius * 0.6,
    );
    return Positioned(
      left: cx - radius,
      top: cy - radius,
      width: radius * 2,
      height: radius * 2,
      child: IgnorePointer(child: _Glow(key: ValueKey(_hint))),
    );
  }

  Widget _positioned(SceneObject object, double w, double h) {
    final size = object.size * w * _rules.scale;
    // Niveau 3 : chaque objet un peu penché, toujours du même côté.
    final angle = _rules.tilt * ((object.id.hashCode % 5) - 2) / 2;
    final found = _found.contains(object);
    final hinted = _hintStep == 2 && object == _target && !_justFound;
    return Positioned(
      left: object.x * w - size / 2,
      top: object.y * h - size / 2,
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: object.name(_language),
        child: GestureDetector(
          key: _keys.putIfAbsent(object.id, GlobalKey.new),
          behavior: HitTestBehavior.opaque,
          onTap: () => _onTap(object),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Niveau 1 : un halo clair aide à voir les objets. Ensuite,
              // ils se fondent dans le décor.
              if (_rules.halo)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.75),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              // L'ombre de l'objet posé sur sa surface.
              Positioned(
                left: size * 0.15,
                right: size * 0.15,
                bottom: size * 0.02,
                height: size * 0.12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(size),
                    gradient: RadialGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.22),
                        Colors.black.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(size * 0.05),
                  child: Transform.rotate(
                    angle: angle,
                    child: PictogramImage(object.image),
                  ),
                ),
              ),
              if (found)
                Positioned(
                  left: -size * 0.12,
                  top: -size * 0.12,
                  right: -size * 0.12,
                  bottom: -size * 0.12,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.green, width: 5),
                      ),
                    ),
                  ),
                ),
              if (hinted)
                Positioned(
                  left: -size * 0.15,
                  top: -size * 0.15,
                  right: -size * 0.15,
                  bottom: -size * 0.15,
                  child: IgnorePointer(child: _Blink(key: ValueKey(_hint))),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Row(
      children: [
        // Ce qu'il faut trouver, en image (niveaux 1 et 2) : l'enfant qui
        // ne comprend pas encore le mot peut jouer aussi. Au niveau 3,
        // seulement le mot.
        if (_rules.picture && !_justFound) ...[
          Semantics(
            label: _instruction,
            child: ExcludeSemantics(
              child: Container(
                width: 64,
                height: 64,
                padding: const EdgeInsets.all(6),
                decoration: trainCard(radius: 16).copyWith(
                  border: Border.all(color: TrainColors.star, width: 3),
                ),
                child: PictogramImage(_target.image),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        TrainButton(
          label: widget.strings.get('seek.hint'),
          icon: Icons.lightbulb_outline_rounded,
          filled: false,
          onPressed: _justFound ? null : _showHint,
        ),
        const SizedBox(width: 12),
        // Les objets trouvés : un appui les ajoute à la phrase de « Parler ».
        Expanded(
          child: SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final object in _found)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Tooltip(
                      message: 'games.seek.add_to_sentence'.tr(),
                      child: Semantics(
                        button: true,
                        label:
                            '${object.name(_language)}, ${'games.seek.add_to_sentence'.tr()}',
                        child: GestureDetector(
                          onTap: () => _addToSentence(object),
                          child: Container(
                            width: 60,
                            padding: const EdgeInsets.all(6),
                            decoration: trainCard(radius: 16),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: PictogramImage(object.image),
                                ),
                                const PositionedDirectional(
                                  end: 0,
                                  bottom: 0,
                                  child: CircleAvatar(
                                    radius: 10,
                                    backgroundColor: TrainColors.violet,
                                    child: Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// La zone du premier indice : une lumière dorée douce qui apparaît.
class _Glow extends ConsumerWidget {
  const _Glow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: animated ? 700 : 0),
      builder: (context, t, _) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              TrainColors.star.withValues(alpha: 0.45 * t),
              TrainColors.star.withValues(alpha: 0.25 * t),
              TrainColors.star.withValues(alpha: 0),
            ],
            stops: const [0, 0.6, 1],
          ),
        ),
      ),
    );
  }
}

/// Un cercle doré qui clignote doucement trois fois (indice), puis reste.
class _Blink extends ConsumerWidget {
  const _Blink({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: animated ? 2400 : 0),
      builder: (context, t, _) {
        final pulse = animated ? (0.5 + 0.5 * cos(t * 6 * pi)) : 1.0;
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: TrainColors.star.withValues(alpha: 0.18 * pulse),
            border: Border.all(
              color: TrainColors.star.withValues(alpha: 0.4 + 0.6 * pulse),
              width: 5,
            ),
          ),
        );
      },
    );
  }
}
