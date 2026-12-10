import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../widgets/game_widgets.dart';
import 'sorting_game.dart';

/// Jeu de tri : glisser chaque objet dans le bon panier (couleur ou
/// forme). Bon panier : l'objet s'y range doucement. Mauvais panier : il
/// revient à sa place, sans son ni rouge. Toucher un panier marche aussi
/// (pour les enfants qui ont du mal à glisser).
class SortingGameScreen extends ConsumerStatefulWidget {
  const SortingGameScreen({
    super.key,
    required this.level,
    required this.round,
    required this.strings,
    required this.onReplay,
    required this.onBack,
  });

  final int level;
  final SortingRound round;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  ConsumerState<SortingGameScreen> createState() => _SortingGameScreenState();
}

class _SortingGameScreenState extends ConsumerState<SortingGameScreen> {
  /// Zones de dépôt d'au moins 120 px.
  static const double minBasketSize = 120;

  final Stopwatch _stopwatch = Stopwatch()..start();
  int _index = 0;
  int _score = 0;
  bool _firstTry = true;

  /// L'objet est en train de se ranger (petite animation).
  bool _placing = false;

  /// Objets rangés dans chaque panier.
  final Map<String, List<SortItem>> _sorted = {};

  GameResult? _result;
  Timer? _nextTimer;

  /// Après un mauvais panier : « Essaie encore une fois ! ».
  bool _tryAgain = false;
  String? _praise;
  final Random _random = Random();

  SortItem get _item => widget.round.items[_index];

  /// L'objet à ranger et les paniers, pour que la mascotte montre le geste.
  final GlobalKey _itemKey = GlobalKey();
  final Map<String, GlobalKey> _basketKeys = {};

  /// La main de la mascotte glisse l'objet dans le bon panier.
  GuideDemo? _guide() {
    if (_placing || _result != null) return null;
    final from = globalRectOf(_itemKey);
    for (final basket in widget.round.baskets) {
      if (!basket.accepts(_item)) continue;
      final key = _basketKeys[basket.id];
      final to = key == null ? null : globalRectOf(key);
      if (from != null && to != null) return GuideDemo.drag(from, to);
    }
    return null;
  }

  String get _instruction => widget.strings.get(
    widget.round.byShape ? 'sorting.by_shape' : 'sorting.by_color',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  @override
  void dispose() {
    _nextTimer?.cancel();
    super.dispose();
  }

  /// La voix dit la consigne, puis l'objet à ranger (« triangle, rouge »),
  /// comme une étape de routine.
  void _speakInstruction() {
    _say('$_instruction ${_itemName(_item)}.');
  }

  void _say(String text) =>
      ref.read(ttsServiceProvider).speak(text, widget.strings.language);

  String _shapeName(SortShape shape) =>
      widget.strings.get('sorting.shapes.${shape.name}');

  String _colorName(SortColor color) =>
      widget.strings.get('sorting.colors.${color.name}');

  /// « triangle, rouge » : la forme et la couleur de l'objet.
  String _itemName(SortItem item) {
    final separator = widget.strings.language == 'ar' ? '، ' : ', ';
    return '${_shapeName(item.shape)}$separator${_colorName(item.color)}';
  }

  /// Toucher un panier : la voix dit sa couleur (ou sa forme), puis l'objet
  /// y est rangé s'il va dedans.
  void _tapBasket(SortBasket basket) {
    if (_placing || _result != null) return;
    final name = _basketLabel(basket);
    if (basket.accepts(_item)) {
      _say(name);
      _drop(basket, speak: false);
    } else {
      _drop(basket, speak: false);
      _say('$name. ${widget.strings.get('try_again')}');
    }
  }

  void _drop(SortBasket basket, {bool speak = true}) {
    if (_placing || _result != null) return;
    if (!basket.accepts(_item)) {
      // Mauvais panier : l'objet reste à sa place, l'enfant réessaie.
      setState(() {
        _firstTry = false;
        _tryAgain = true;
      });
      if (speak) _say(widget.strings.get('try_again'));
      return;
    }
    if (_firstTry) _score++;
    unawaited(ref.read(voicePlayerProvider).playSuccess());
    final settings = ref.read(settingsProvider);
    final praise = widget.strings.praise(_random, previous: _praise);
    setState(() {
      _placing = true;
      _tryAgain = false;
      _praise = praise;
      _sorted.putIfAbsent(basket.id, () => []).add(_item);
    });
    // Après le nom du panier touché, s'il y en a un.
    if (speak) {
      _say(praise);
    } else {
      unawaited(
        ref
            .read(ttsServiceProvider)
            .waitUntilDone()
            .then((_) => mounted ? _say(praise) : null),
      );
    }
    _nextTimer = Timer(
      settings.duration(const Duration(milliseconds: 700)) +
          const Duration(milliseconds: 300),
      _next,
    );
  }

  void _next() {
    if (!mounted) return;
    if (_index + 1 >= widget.round.items.length) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _firstTry = true;
      _placing = false;
      _tryAgain = false;
    });
    // L'objet suivant est annoncé.
    _say(_itemName(_item));
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    final result = await finishGame(
      ref,
      game: GameType.sorting,
      level: widget.level,
      score: _score,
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
      widget.onBack();
    } else {
      _stopwatch.start();
    }
  }

  String _basketLabel(SortBasket basket) => basket.color != null
      ? widget.strings.get('sorting.colors.${basket.color!.name}')
      : widget.strings.get('sorting.shapes.${basket.shape!.name}');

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

    final settings = ref.watch(settingsProvider);
    final item = _item;

    return GameStage(
      progress: (_index + (_placing ? 1 : 0)) / widget.round.items.length,
      onPause: _pause,
      onListen: _speakInstruction,
      instruction: _instruction,
      hint: _tryAgain ? widget.strings.get('try_again') : null,
      language: widget.strings.language,
      guide: _guide,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = widget.round.baskets.length;
          final basketSize = max(
            minBasketSize,
            min(
              (constraints.maxWidth - 32 - 16 * (count - 1)) / count,
              constraints.maxHeight * 0.4,
            ),
          ).clamp(minBasketSize, 200.0).toDouble();
          final itemSize = (settings.tailleImages.pixels * 1.2)
              .clamp(80.0, max(80.0, constraints.maxHeight - basketSize - 64))
              .toDouble();

          final object = SortShapeView(
            shape: item.shape,
            color: item.color.color,
            size: itemSize,
          );

          return Column(
            children: [
              Expanded(
                child: Center(
                  child: AnimatedScale(
                    scale: _placing ? 0.2 : 1,
                    duration: settings.duration(
                      const Duration(milliseconds: 600),
                    ),
                    curve: Curves.easeInOut,
                    child: AnimatedOpacity(
                      opacity: _placing ? 0 : 1,
                      duration: settings.duration(
                        const Duration(milliseconds: 600),
                      ),
                      // Toucher l'objet : la voix dit son nom.
                      child: Semantics(
                        button: true,
                        label: _itemName(item),
                        child: GestureDetector(
                          onTap: () => _say(_itemName(item)),
                          child: Draggable<SortItem>(
                            key: ValueKey(_index),
                            data: item,
                            maxSimultaneousDrags: _placing ? 0 : 1,
                            feedback: Material(
                              color: Colors.transparent,
                              child: object,
                            ),
                            childWhenDragging: Opacity(
                              opacity: 0.25,
                              child: object,
                            ),
                            child: KeyedSubtree(key: _itemKey, child: object),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final basket in widget.round.baskets)
                      _BasketView(
                        key: _basketKeys.putIfAbsent(basket.id, GlobalKey.new),
                        basket: basket,
                        size: basketSize,
                        label: _basketLabel(basket),
                        sorted: _sorted[basket.id] ?? const [],
                        onDrop: () => _drop(basket),
                        onTap: () => _tapBasket(basket),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Un panier : zone de dépôt d'au moins 120 px, avec les objets déjà
/// rangés en petit.
class _BasketView extends StatelessWidget {
  const _BasketView({
    super.key,
    required this.basket,
    required this.size,
    required this.label,
    required this.sorted,
    required this.onDrop,
    required this.onTap,
  });

  final SortBasket basket;
  final double size;
  final String label;
  final List<SortItem> sorted;
  final VoidCallback onDrop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = basket.color?.color;
    final shape = basket.shape;

    return Semantics(
      button: true,
      label: label,
      child: DragTarget<SortItem>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (_) => onDrop(),
        builder: (context, candidates, _) {
          final hovering = candidates.isNotEmpty;
          return GestureDetector(
            onTap: onTap,
            child: Container(
              width: size,
              height: size,
              padding: const EdgeInsets.all(8),
              decoration:
                  trainCard(
                    color: color == null
                        ? Colors.white
                        : Color.alphaBlend(
                            color.withValues(alpha: 0.25),
                            Colors.white,
                          ),
                  ).copyWith(
                    border: Border.all(
                      color: color ?? TrainColors.violetLight,
                      width: hovering ? 8 : 5,
                    ),
                  ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (shape != null)
                    SortShapeView(
                      shape: shape,
                      color: AppTheme.text.withValues(alpha: 0.35),
                      size: size * 0.6,
                      outline: true,
                    ),
                  if (sorted.isNotEmpty)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          for (final item in sorted)
                            SortShapeView(
                              shape: item.shape,
                              color: item.color.color,
                              size: 18,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
