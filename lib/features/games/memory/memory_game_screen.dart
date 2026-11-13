import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/pictogram_image.dart';
import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../../data/models/pictogram.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_rules.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../widgets/game_widgets.dart';

/// Une carte du jeu Mémoire.
class MemoryCard {
  const MemoryCard(this.key, this.pictogram);

  /// Unique pour chaque carte (deux cartes identiques ont le même
  /// pictogramme mais pas la même clé).
  final int key;
  final Pictogram pictogram;
}

/// Nombre de paires : 2, 3 puis 4 (4, 6 puis 8 cartes) selon le niveau.
int memoryPairsForLevel(int level) => level.clamp(1, GameRules.maxLevel) + 1;

/// Les cartes mélangées d'une partie : [memoryPairsForLevel] paires tirées
/// parmi [pool] (pictogrammes de base).
List<MemoryCard> buildMemoryCards({
  required List<Pictogram> pool,
  required int level,
  required Random random,
}) {
  final picked = ([
    ...pool,
  ]..shuffle(random)).take(memoryPairsForLevel(level)).toList();
  var key = 0;
  return [
    for (final pictogram in picked) ...[
      MemoryCard(key++, pictogram),
      MemoryCard(key++, pictogram),
    ],
  ]..shuffle(random);
}

/// Score sur 10 : chaque paire ratée (deux cartes différentes) enlève un
/// point.
int memoryScore(int mistakes) => (GameRules.questionsPerGame - mistakes).clamp(
  0,
  GameRules.questionsPerGame,
);

/// Jeu « Mémoire » : retourner 2 cartes identiques.
class MemoryGameScreen extends ConsumerStatefulWidget {
  const MemoryGameScreen({
    super.key,
    required this.level,
    required this.cards,
    required this.strings,
    required this.onReplay,
    required this.onBack,
  });

  final int level;
  final List<MemoryCard> cards;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  ConsumerState<MemoryGameScreen> createState() => _MemoryGameScreenState();
}

class _MemoryGameScreenState extends ConsumerState<MemoryGameScreen> {
  /// Temps pendant lequel deux cartes différentes restent visibles.
  static const Duration _showPause = Duration(milliseconds: 1100);

  final Stopwatch _stopwatch = Stopwatch()..start();
  final Set<int> _matched = {};
  final List<int> _open = [];
  int _mistakes = 0;
  Timer? _hideTimer;
  GameResult? _result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precachePictograms(context, [
      for (final card in widget.cards) card.pictogram.image,
    ]);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _speakInstruction() {
    ref
        .read(ttsServiceProvider)
        .speak(
          widget.strings.get('memory.instruction'),
          widget.strings.language,
        );
  }

  void _onTap(MemoryCard card) {
    if (_open.length >= 2 ||
        _open.contains(card.key) ||
        _matched.contains(card.key)) {
      return;
    }
    setState(() => _open.add(card.key));
    ref
        .read(voicePlayerProvider)
        .speakPictogram(card.pictogram, widget.strings.language);
    if (_open.length < 2) return;

    final first = widget.cards.firstWhere((c) => c.key == _open.first);
    if (first.pictogram.id == card.pictogram.id) {
      unawaited(ref.read(voicePlayerProvider).playSuccess());
      setState(() {
        _matched.addAll(_open);
        _open.clear();
      });
      if (_matched.length == widget.cards.length) {
        _hideTimer = Timer(_showPause, _finish);
      }
    } else {
      _mistakes++;
      _hideTimer = Timer(_showPause, () {
        if (mounted) setState(_open.clear);
      });
    }
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    ref
        .read(ttsServiceProvider)
        .speak(widget.strings.get('bravo'), widget.strings.language);
    final result = await finishGame(
      ref,
      game: GameType.memory,
      level: widget.level,
      score: memoryScore(_mistakes),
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
      _hideTimer?.cancel();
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
        body: SafeArea(
          child: GameEndView(
            result: result,
            onReplay: widget.onReplay,
            onBack: widget.onBack,
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            GameTopBar(
              progress: _matched.length / widget.cards.length,
              onPause: _pause,
              onListen: _speakInstruction,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: Text(
                widget.strings.get('memory.instruction'),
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
                  final count = widget.cards.length;
                  final landscape =
                      constraints.maxWidth > constraints.maxHeight;
                  final columns = landscape ? count ~/ 2 : 2;
                  final rows = (count / columns).ceil();
                  final size = min(
                    (constraints.maxWidth - 32 - 12 * (columns - 1)) / columns,
                    (constraints.maxHeight - 32 - 12 * (rows - 1)) / rows,
                  ).clamp(64.0, 220.0);

                  return Center(
                    child: SizedBox(
                      width: columns * size + 12 * (columns - 1),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final card in widget.cards)
                            _MemoryCardView(
                              key: ValueKey(card.key),
                              card: card,
                              size: size,
                              faceUp:
                                  _open.contains(card.key) ||
                                  _matched.contains(card.key),
                              matched: _matched.contains(card.key),
                              onTap: () => _onTap(card),
                            ),
                        ],
                      ),
                    ),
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

class _MemoryCardView extends ConsumerWidget {
  const _MemoryCardView({
    super.key,
    required this.card,
    required this.size,
    required this.faceUp,
    required this.matched,
    required this.onTap,
  });

  final MemoryCard card;
  final double size;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final primary = Theme.of(context).colorScheme.primary;

    return Semantics(
      button: !faceUp,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedSwitcher(
          duration: settings.duration(const Duration(milliseconds: 300)),
          child: Container(
            key: ValueKey(faceUp),
            width: size,
            height: size,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: faceUp ? Colors.white : primary.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(
                color: matched ? Colors.green : Colors.transparent,
                width: 5,
              ),
            ),
            child: faceUp
                ? PictogramImage(card.pictogram.image)
                : const Icon(
                    Icons.question_mark_rounded,
                    size: 48,
                    color: Colors.white,
                  ),
          ),
        ),
      ),
    );
  }
}
