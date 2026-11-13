import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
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

  SortItem get _item => widget.round.items[_index];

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

  void _speakInstruction() {
    ref.read(ttsServiceProvider).speak(_instruction, widget.strings.language);
  }

  void _drop(SortBasket basket) {
    if (_placing || _result != null) return;
    if (!basket.accepts(_item)) {
      // Mauvais panier : l'objet reste à sa place, l'enfant réessaie.
      setState(() => _firstTry = false);
      return;
    }
    if (_firstTry) _score++;
    unawaited(ref.read(voicePlayerProvider).playSuccess());
    final settings = ref.read(settingsProvider);
    setState(() {
      _placing = true;
      _sorted.putIfAbsent(basket.id, () => []).add(_item);
    });
    ref
        .read(ttsServiceProvider)
        .speak(widget.strings.get('bravo'), widget.strings.language);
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
    });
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

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            GameTopBar(
              progress:
                  (_index + (_placing ? 1 : 0)) / widget.round.items.length,
              onPause: _pause,
              onListen: _speakInstruction,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: Text(
                _instruction,
                textAlign: TextAlign.center,
                textDirection: widget.strings.language == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            Expanded(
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
                      .clamp(
                        80.0,
                        max(80.0, constraints.maxHeight - basketSize - 64),
                      )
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
                                child: object,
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
                                basket: basket,
                                size: basketSize,
                                label: _basketLabel(basket),
                                sorted: _sorted[basket.id] ?? const [],
                                onDrop: () => _drop(basket),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un panier : zone de dépôt d'au moins 120 px, avec les objets déjà
/// rangés en petit.
class _BasketView extends StatelessWidget {
  const _BasketView({
    required this.basket,
    required this.size,
    required this.label,
    required this.sorted,
    required this.onDrop,
  });

  final SortBasket basket;
  final double size;
  final String label;
  final List<SortItem> sorted;
  final VoidCallback onDrop;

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
            onTap: onDrop,
            child: Container(
              width: size,
              height: size,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color?.withValues(alpha: 0.25) ?? Colors.white,
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(
                  color: color ?? AppTheme.text.withValues(alpha: 0.3),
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
