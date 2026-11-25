import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/big_button.dart';
import '../games/game_finish.dart';
import '../games/game_strings.dart';
import '../games/game_type.dart';
import '../games/widgets/game_widgets.dart';
import '../settings/settings_provider.dart';
import 'counting.dart';
import 'counting_games.dart';
import 'train_widgets.dart';

/// Manches d'une partie de « Remplis le panier ».
const int basketRounds = 5;

/// Plus grand nombre demandé : 1 → 5, 2 → 8, 3 → 12 (au-delà, faire
/// glisser les objets un par un devient trop long).
int basketMaxForLevel(int level) => switch (level) {
  <= 1 => 5,
  2 => 8,
  _ => 12,
};

/// « Remplis le panier » : la voix demande « Mets 4 pommes dans le
/// panier » ; l'enfant fait glisser les objets un par un dans le panier
/// (ou les touche). Chaque objet déposé est compté à voix haute. Un objet
/// en trop se retire en le faisant glisser hors du panier. « J'ai fini »
/// vérifie : comme dans les autres jeux, pas de rouge ni de son d'erreur,
/// la voix dit seulement combien il y en a et combien il en faut.
class BasketGameScreen extends ConsumerStatefulWidget {
  const BasketGameScreen({
    super.key,
    required this.level,
    required this.strings,
    required this.targets,
    required this.onReplay,
    required this.onBack,
  });

  final int level;
  final GameStrings strings;

  /// Le nombre demandé à chaque manche.
  final List<int> targets;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  /// Les nombres d'une partie, de 1 au maximum du niveau.
  static List<int> drawTargets({
    required int level,
    required Random random,
    List<int> rework = const [],
  }) => drawNumbers(
    max: basketMaxForLevel(level),
    count: basketRounds,
    random: random,
    rework: rework,
  );

  @override
  ConsumerState<BasketGameScreen> createState() => _BasketGameScreenState();
}

class _BasketGameScreenState extends ConsumerState<BasketGameScreen> {
  static const Duration _bravoPause = Duration(milliseconds: 1500);
  static const String _fromSupply = 'supply';
  static const String _fromBasket = 'basket';

  final Stopwatch _stopwatch = Stopwatch()..start();
  final List<String> _found = [];
  final List<String> _missed = [];

  int _round = 0;
  int _inBasket = 0;
  int _score = 0;
  bool _firstTry = true;
  bool _done = false;
  GameResult? _result;
  Timer? _nextTimer;

  int get _target => widget.targets[_round];

  /// Objets proposés : quelques-uns de plus que demandé.
  int get _supplyTotal => _target + 3;

  GameStrings get _strings => widget.strings;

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

  Future<void> _say(String text) =>
      ref.read(ttsServiceProvider).speak(text, _strings.language);

  String _instruction(String n) {
    final item = ref.read(countItemProvider);
    final key = _target == 1 ? 'put_one' : 'put';
    return _strings.get('counting.$key.${item.textKey}', {
      'n': n,
      'name': item.name(_strings.language),
    });
  }

  Future<void> _speakInstruction() async {
    if (!mounted || _result != null) return;
    await _say(_instruction(_strings.numberWord(_target)));
  }

  void _add() {
    if (_done || _inBasket >= _supplyTotal) return;
    setState(() => _inBasket++);
    _say(_strings.numberWord(_inBasket));
  }

  void _remove() {
    if (_done || _inBasket <= 0) return;
    setState(() => _inBasket--);
    if (_inBasket > 0) _say(_strings.numberWord(_inBasket));
  }

  void _check() {
    if (_done) return;
    if (_inBasket == _target) {
      unawaited(ref.read(voicePlayerProvider).playSuccess());
      if (_firstTry) {
        _score++;
        _found.add('$_target');
      } else {
        _missed.add('$_target');
      }
      setState(() => _done = true);
      _say(_strings.get('bravo'));
      _nextTimer = Timer(_bravoPause, _next);
      return;
    }
    // Pas de son d'erreur : la voix dit seulement où on en est.
    _firstTry = false;
    _say(
      _strings.get('counting.basket_retry', {
        'k': _strings.numberWord(_inBasket),
        'n': _strings.numberWord(_target),
      }),
    );
  }

  void _next() {
    if (!mounted) return;
    if (_round + 1 >= widget.targets.length) {
      _finish();
      return;
    }
    setState(() {
      _round++;
      _inBasket = 0;
      _firstTry = true;
      _done = false;
    });
    _speakInstruction();
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    final result = await finishGame(
      ref,
      game: GameType.basket,
      level: widget.level,
      score: _score,
      total: widget.targets.length,
      duration: _stopwatch.elapsed,
      found: _found,
      missed: _missed,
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

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final background = Theme.of(context).brightness == Brightness.light
        ? TrainColors.cream
        : null;
    if (result != null) {
      return Scaffold(
        backgroundColor: background,
        body: SafeArea(
          child: GameEndView(
            result: result,
            onReplay: widget.onReplay,
            onBack: widget.onBack,
            celebration: const TrainArrival(),
          ),
        ),
      );
    }

    final profile = ref.watch(countingProfileProvider);
    final item = ref.watch(countItemProvider);
    final textTheme = Theme.of(context).textTheme;
    final direction = _strings.language == 'ar'
        ? TextDirection.rtl
        : TextDirection.ltr;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            GameTopBar(
              train: true,
              progress: (_round + (_done ? 1 : 0)) / widget.targets.length,
              onPause: _pause,
              onListen: _speakInstruction,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: Text(
                _instruction(_strings.digits(_target, profile)),
                textAlign: TextAlign.center,
                textDirection: direction,
                style: textTheme.headlineMedium,
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final landscape =
                      constraints.maxWidth > constraints.maxHeight;
                  final supply = _Area(
                    accepts: _fromBasket,
                    onAccept: _remove,
                    child: _Items(
                      count: _supplyTotal - _inBasket,
                      item: item,
                      origin: _fromSupply,
                      enabled: !_done,
                      onTap: _add,
                    ),
                  );
                  final basket = _Area(
                    accepts: _fromSupply,
                    onAccept: _add,
                    basket: true,
                    highlight: _done,
                    child: _Items(
                      count: _inBasket,
                      item: item,
                      origin: _fromBasket,
                      enabled: !_done,
                      onTap: _remove,
                    ),
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Flex(
                      direction: landscape ? Axis.horizontal : Axis.vertical,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: supply),
                        const SizedBox(width: 16, height: 16),
                        Expanded(child: basket),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: BigButton(
                icon: Icons.check_rounded,
                label: _strings.get('counting.finished'),
                onPressed: _done ? null : _check,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une zone où l'on peut déposer des objets : la réserve, ou le panier.
class _Area extends ConsumerWidget {
  const _Area({
    required this.accepts,
    required this.onAccept,
    required this.child,
    this.basket = false,
    this.highlight = false,
  });

  /// L'origine des objets acceptés.
  final String accepts;
  final VoidCallback onAccept;
  final Widget child;
  final bool basket;

  /// Bonne réponse : contour vert.
  final bool highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data == accepts,
      onAcceptWithDetails: (_) => onAccept(),
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        final (wagon, wagonShadow) = TrainColors.wagons[0];
        final box = AnimatedContainer(
          duration: settings.duration(const Duration(milliseconds: 200)),
          decoration: BoxDecoration(
            // Le wagon à remplir ; la réserve est un quai clair.
            color: basket ? wagon : Colors.white.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppTheme.radius),
            boxShadow: basket
                ? [BoxShadow(color: wagonShadow, offset: const Offset(0, 5))]
                : const [],
            border: Border.all(
              color: highlight
                  ? Colors.green
                  : hovering
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              width: 5,
            ),
          ),
          child: Padding(padding: const EdgeInsets.all(12), child: child),
        );
        if (!basket) return box;
        return Column(
          children: [
            Expanded(child: box),
            const SizedBox(height: 4),
            const _WagonWheels(),
          ],
        );
      },
    );
  }
}

/// Les roues sous le wagon.
class _WagonWheels extends StatelessWidget {
  const _WagonWheels();

  @override
  Widget build(BuildContext context) {
    const wheel = DecoratedBox(
      decoration: BoxDecoration(
        color: TrainColors.wheel,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: 26),
    );
    return const Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [wheel, wheel],
    );
  }
}

/// Les objets d'une zone, bien espacés. Chacun se fait glisser vers
/// l'autre zone, ou se touche ([onTap]) pour y aller directement.
class _Items extends StatelessWidget {
  const _Items({
    required this.count,
    required this.item,
    required this.origin,
    required this.enabled,
    required this.onTap,
  });

  final int count;
  final CountItem item;
  final String origin;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.expand();
    return LayoutBuilder(
      builder: (context, constraints) {
        // Lignes de 5 au plus, objets de 44 à 88 px.
        final columns = min(count, 5);
        final rows = (count / 5).ceil();
        final cell = min(
          constraints.maxWidth / columns,
          constraints.maxHeight / rows,
        ).clamp(52.0, 104.0);
        final size = cell * 0.82;
        return Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            runAlignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                SizedBox.square(
                  dimension: cell,
                  child: Center(child: _draggable(size)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _draggable(double size) {
    final view = CountObjectView(item: item, size: size);
    if (!enabled) return view;
    return Draggable<String>(
      data: origin,
      feedback: Material(
        type: MaterialType.transparency,
        child: CountObjectView(item: item, size: size, lit: true),
      ),
      childWhenDragging: Opacity(opacity: 0.25, child: view),
      child: GestureDetector(onTap: onTap, child: view),
    );
  }
}
