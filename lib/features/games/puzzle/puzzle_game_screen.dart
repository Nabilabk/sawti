import 'dart:async';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pictogram_image.dart';
import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../../core/widgets/pop_on_tap.dart';
import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../games_menu_screen.dart' show gameTints;
import '../widgets/game_widgets.dart';
import 'puzzle_game.dart';

/// Choix de l'image du puzzle : les photos de l'enfant et du parent en
/// premier, puis les pictogrammes.
class PuzzlePicker extends StatelessWidget {
  const PuzzlePicker({
    super.key,
    required this.images,
    required this.language,
    required this.onPick,
    required this.onBack,
  });

  final List<PuzzleImage> images;
  final String language;
  final ValueChanged<PuzzleImage> onPick;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return TrainPage(
      title: GameType.puzzle.titleKey.tr(),
      bubble: 'games.puzzle.choose'.tr(),
      onBack: onBack,
      child: LayoutBuilder(
        builder: (context, constraints) => GridView.count(
          // Tout en bas : la place du nuage du coin calme.
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          crossAxisCount: constraints.maxWidth >= 700
              ? 5
              : constraints.maxWidth >= 450
              ? 4
              : 3,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          children: [
            for (final (i, image) in images.indexed)
              Semantics(
                button: true,
                label: image.isMe
                    ? 'games.puzzle.me'.tr()
                    : image.name(language),
                child: PopOnTap(
                  scale: 1.04,
                  child: GestureDetector(
                    onTap: () => onPick(image),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      padding: image.isPhoto
                          ? EdgeInsets.zero
                          : const EdgeInsets.all(10),
                      decoration: trainCard(
                        radius: 22,
                        color: image.isPhoto
                            ? Colors.white
                            : gameTints[i % gameTints.length].$1,
                      ),
                      child: PictogramImage(
                        image.image,
                        fit: image.isPhoto ? BoxFit.cover : BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Le puzzle : les pièces carrées sont mélangées autour du cadre où
/// l'image apparaît en filigrane. L'enfant les fait glisser ; une pièce
/// lâchée près de sa place s'y aimante, une autre revient sur le côté.
class PuzzleGameScreen extends ConsumerStatefulWidget {
  const PuzzleGameScreen({
    super.key,
    required this.level,
    required this.image,
    required this.strings,
    required this.onReplay,
    required this.onBack,
    this.random,
  });

  final int level;
  final PuzzleImage image;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;
  final Random? random;

  @override
  ConsumerState<PuzzleGameScreen> createState() => _PuzzleGameScreenState();
}

class _PuzzleGameScreenState extends ConsumerState<PuzzleGameScreen> {
  /// Temps pour regarder l'image entière avant le puzzle suivant.
  static const Duration _showWhole = Duration(milliseconds: 2600);

  late final Random _random = widget.random ?? Random();
  late final ImageProvider _provider = puzzleImageProvider(widget.image.image);
  late final List<int> _puzzles = puzzlePiecesForLevel(widget.level);
  final Stopwatch _stopwatch = Stopwatch()..start();
  final GlobalKey _boardKey = GlobalKey();

  int _puzzle = 0;
  int _mistakes = 0;

  /// Pièces posées avant ce puzzle (barre de progression).
  int _placedBefore = 0;

  /// Ordre des pièces sur les côtés (mélangé).
  late List<int> _order;
  final Set<int> _placed = {};
  int? _dragging;
  Offset _dragDelta = Offset.zero;

  /// La dernière pièce lâchée passe devant les autres.
  int? _lastMoved;
  bool _complete = false;
  PuzzleLayout? _layout;
  GameResult? _result;
  Timer? _nextTimer;

  int get _pieces => _puzzles[_puzzle];
  ({int cols, int rows}) get _grid => puzzleGrid(_pieces);

  String get _language => widget.strings.language;
  String get _instruction => widget.strings.get('puzzle.instruction');

  @override
  void initState() {
    super.initState();
    _shuffle();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(_provider, context, onError: (_, _) {});
  }

  @override
  void dispose() {
    _nextTimer?.cancel();
    super.dispose();
  }

  void _shuffle() {
    _order = List.generate(_pieces, (i) => i)..shuffle(_random);
    // Jamais toutes les pièces déjà dans l'ordre (2 pièces : on les
    // inverse).
    if (_pieces > 1 &&
        List.generate(_pieces, (i) => i).join() == _order.join()) {
      _order = _order.reversed.toList();
    }
  }

  void _speakInstruction() {
    if (!mounted || _result != null) return;
    ref.read(ttsServiceProvider).speak(_instruction, _language);
  }

  Offset _home(PuzzleLayout layout, int piece) =>
      layout.homes[_order.indexOf(piece)];

  Offset _position(PuzzleLayout layout, int piece) {
    if (_placed.contains(piece)) return layout.slot(piece, _grid.cols);
    final home = _home(layout, piece);
    return _dragging == piece ? home + _dragDelta : home;
  }

  void _onDragStart(int piece) {
    if (_placed.contains(piece) || _complete || _dragging != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dragging = piece;
      _dragDelta = Offset.zero;
      _lastMoved = piece;
    });
  }

  void _onDragUpdate(int piece, DragUpdateDetails details) {
    if (_dragging != piece) return;
    setState(() => _dragDelta += details.delta);
  }

  void _onDragEnd(int piece) {
    final layout = _layout;
    if (_dragging != piece || layout == null) return;
    final center =
        _home(layout, piece) +
        _dragDelta +
        Offset(layout.piece / 2, layout.piece / 2);
    final near = layout.piece * 0.45;
    Offset slotCenter(int i) =>
        layout.slot(i, _grid.cols) + Offset(layout.piece / 2, layout.piece / 2);

    if ((center - slotCenter(piece)).distance <= near) {
      // Sa place : la pièce s'aimante.
      unawaited(ref.read(voicePlayerProvider).playSuccess());
      setState(() {
        _placed.add(piece);
        _dragging = null;
      });
      if (_placed.length == _pieces) _onComplete();
      return;
    }
    // Lâchée sur la place d'une autre pièce : c'est une erreur (sans son
    // d'erreur), la pièce revient sur le côté.
    for (var i = 0; i < _pieces; i++) {
      if (i != piece &&
          !_placed.contains(i) &&
          (center - slotCenter(i)).distance <= near) {
        _mistakes++;
        break;
      }
    }
    setState(() => _dragging = null);
  }

  void _onComplete() {
    final name = widget.image.name(_language);
    final sentence = widget.image.isMe
        ? widget.strings.get('puzzle.done_me', {'name': name})
        : widget.strings.get('puzzle.done', {'name': name});
    setState(() => _complete = true);
    ref.read(ttsServiceProvider).speak(sentence, _language);
    _nextTimer = Timer(_showWhole, _next);
  }

  void _next() {
    if (!mounted) return;
    if (_puzzle + 1 >= _puzzles.length) {
      unawaited(_finish());
      return;
    }
    setState(() {
      _placedBefore += _pieces;
      _puzzle++;
      _placed.clear();
      _complete = false;
      _lastMoved = null;
      _shuffle();
    });
    _speakInstruction();
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    final result = await finishGame(
      ref,
      game: GameType.puzzle,
      level: widget.level,
      score: puzzleScore(_mistakes),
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

  /// La main de la mascotte glisse une pièce à sa place.
  GuideDemo? _guide() {
    final layout = _layout;
    final box = _boardKey.currentContext?.findRenderObject();
    if (layout == null || _complete || box is! RenderBox || !box.attached) {
      return null;
    }
    for (final piece in _order) {
      if (_placed.contains(piece)) continue;
      final size = Size.square(layout.piece);
      Rect global(Offset local) => box.localToGlobal(local) & size;
      return GuideDemo.drag(
        global(_home(layout, piece)),
        global(layout.slot(piece, _grid.cols)),
      );
    }
    return null;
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
    final total = _puzzles.fold(0, (sum, n) => sum + n);
    return GameStage(
      progress: (_placedBefore + _placed.length) / total,
      onPause: _pause,
      onListen: _speakInstruction,
      instruction: _complete ? widget.strings.get('bravo') : _instruction,
      language: _language,
      guide: _guide,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: LayoutBuilder(builder: _board),
      ),
    );
  }

  Widget _board(BuildContext context, BoxConstraints constraints) {
    final settings = ref.watch(settingsProvider);
    final grid = _grid;
    final layout = PuzzleLayout.compute(
      constraints.biggest,
      cols: grid.cols,
      rows: grid.rows,
    );
    _layout = layout;
    final s = layout.piece;
    final dark = Theme.of(context).brightness == Brightness.dark;

    // La pièce déplacée (ou qui revient) passe devant.
    final order = [
      for (var i = 0; i < _pieces; i++)
        if (i != _dragging && i != _lastMoved) i,
      ?_lastMoved,
      if (_dragging != null && _dragging != _lastMoved) _dragging!,
    ];

    return Stack(
      key: _boardKey,
      children: [
        // Le cadre, avec l'image en filigrane très pâle.
        Positioned.fromRect(
          rect: layout.frame.inflate(6),
          child: AnimatedContainer(
            duration: settings.duration(const Duration(milliseconds: 400)),
            padding: const EdgeInsets.all(6),
            decoration: trainCard(radius: 14).copyWith(
              border: Border.all(
                color: _complete ? Colors.green : TrainColors.violetLight,
                width: _complete ? 5 : 3,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: dark ? 0.22 : 0.16,
                  child: Image(image: _provider, fit: BoxFit.cover),
                ),
                CustomPaint(
                  painter: _GridPainter(cols: grid.cols, rows: grid.rows),
                ),
              ],
            ),
          ),
        ),
        for (final piece in order)
          AnimatedPositioned(
            key: ValueKey('piece_${_puzzle}_$piece'),
            duration: _dragging == piece
                ? Duration.zero
                : settings.duration(const Duration(milliseconds: 380)),
            curve: _placed.contains(piece)
                ? Curves.easeOutBack
                : Curves.easeInOut,
            left: _position(layout, piece).dx,
            top: _position(layout, piece).dy,
            width: s,
            height: s,
            child: Semantics(
              label: widget.strings.get('puzzle.piece', {'n': '${piece + 1}'}),
              child: GestureDetector(
                onPanStart: (_) => _onDragStart(piece),
                onPanUpdate: (details) => _onDragUpdate(piece, details),
                onPanEnd: (_) => _onDragEnd(piece),
                onPanCancel: () => _onDragEnd(piece),
                child: _PuzzlePiece(
                  provider: _provider,
                  index: piece,
                  cols: grid.cols,
                  rows: grid.rows,
                  size: s,
                  placed: _placed.contains(piece),
                  lifted: _dragging == piece,
                ),
              ),
            ),
          ),
        // L'image entière apparaît, sans les traits entre les pièces.
        if (_complete)
          Positioned.fromRect(
            rect: layout.frame,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: settings.duration(const Duration(milliseconds: 500)),
              builder: (context, value, child) =>
                  Opacity(opacity: value, child: child),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image(image: _provider, fit: BoxFit.cover),
              ),
            ),
          ),
      ],
    );
  }
}

/// Une pièce : le morceau de l'image à sa place dans la grille.
class _PuzzlePiece extends StatelessWidget {
  const _PuzzlePiece({
    required this.provider,
    required this.index,
    required this.cols,
    required this.rows,
    required this.size,
    required this.placed,
    required this.lifted,
  });

  final ImageProvider provider;
  final int index;
  final int cols;
  final int rows;
  final double size;
  final bool placed;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final col = index % cols;
    final row = index ~/ cols;
    return AnimatedScale(
      scale: lifted ? 1.06 : 1,
      duration: const Duration(milliseconds: 120),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(placed ? 2 : 10),
          border: placed ? null : Border.all(color: Colors.white, width: 3),
          boxShadow: placed
              ? null
              : [
                  BoxShadow(
                    color: TrainColors.ink.withValues(
                      alpha: lifted ? 0.3 : 0.18,
                    ),
                    blurRadius: lifted ? 14 : 6,
                    offset: Offset(0, lifted ? 6 : 3),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(placed ? 2 : 8),
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: cols * size,
            maxWidth: cols * size,
            minHeight: rows * size,
            maxHeight: rows * size,
            child: Transform.translate(
              offset: Offset(-col * size, -row * size),
              child: Image(image: provider, fit: BoxFit.cover),
            ),
          ),
        ),
      ),
    );
  }
}

/// Les traits pâles des places dans le cadre.
class _GridPainter extends CustomPainter {
  const _GridPainter({required this.cols, required this.rows});

  final int cols;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = TrainColors.violetLight.withValues(alpha: 0.7)
      ..strokeWidth = 2;
    final w = size.width / cols;
    final h = size.height / rows;
    for (var c = 1; c < cols; c++) {
      _dashed(canvas, Offset(c * w, 0), Offset(c * w, size.height), paint);
    }
    for (var r = 1; r < rows; r++) {
      _dashed(canvas, Offset(0, r * h), Offset(size.width, r * h), paint);
    }
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 8.0;
    final length = (b - a).distance;
    final step = (b - a) / length;
    for (var d = 0.0; d < length; d += dash * 2) {
      canvas.drawLine(a + step * d, a + step * min(d + dash, length), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.cols != cols || oldDelegate.rows != rows;
}
