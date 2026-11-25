import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/repositories/child_repository.dart';
import '../games/game_progress_store.dart';
import '../games/game_strings.dart';
import '../settings/settings_provider.dart';
import 'counting.dart';
import 'train_widgets.dart';

/// « Découvrir les nombres » : la locomotive porte le chiffre, le mot est
/// écrit dessous, et les objets voyagent dans des wagons de 5 places. La
/// voix dit le nombre ; chaque objet touché s'allume, reçoit son numéro, et
/// la mascotte compte « 1, 2, 3… », puis répète le total au dernier.
///
/// Les flèches vont de 1 à 10 ; quand l'enfant a compté les 10 objets du
/// nombre 10, elles vont jusqu'à 20 (gardé sur l'appareil).
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  /// Clé (préférences) : l'enfant a débloqué les nombres de 11 à 20.
  static String unlockKey(String childId) => 'counting_discover_20_$childId';

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  int _number = 1;

  /// Objet touché → son numéro de comptage (1, 2, 3...).
  final Map<int, int> _counted = {};

  /// Ce que la mascotte vient de dire.
  String? _said;

  String get _unlockKey =>
      DiscoverScreen.unlockKey(ref.read(playingChildIdProvider));

  bool get _upTo20 =>
      ref.read(sharedPreferencesProvider).getBool(_unlockKey) ?? false;

  int get _limit => _upTo20 ? countingMax : 10;

  String get _language =>
      ref.read(selectedChildProvider)?.language ?? context.locale.languageCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sayNumber());
  }

  Future<GameStrings> get _strings =>
      ref.read(gameStringsProvider(_language).future);

  Future<void> _say(String text) =>
      ref.read(ttsServiceProvider).speak(text, _language);

  Future<void> _sayNumber() async {
    if (!mounted) return;
    final strings = await _strings;
    await _say(strings.numberWord(_number));
  }

  void _go(int delta) {
    final next = _number + delta;
    if (next < 1 || next > _limit) return;
    setState(() {
      _number = next;
      _counted.clear();
      _said = null;
    });
    _sayNumber();
  }

  Future<void> _touch(int index) async {
    if (_counted.containsKey(index)) return;
    final strings = await _strings;
    final counted = _counted.length + 1;
    final word = strings.numberWord(counted);
    if (!mounted) return;
    setState(() {
      _counted[index] = counted;
      _said = '$word !';
    });
    if (counted < _number) {
      await _say(word);
      return;
    }
    // Le dernier : la voix dit son numéro puis répète le total.
    final total = strings.get('counting.total', {
      'n': strings.numberWord(_number),
    });
    if (mounted) setState(() => _said = total);
    await _say('$word. $total');
    if (_number == 10 && !_upTo20) {
      await ref.read(sharedPreferencesProvider).setBool(_unlockKey, true);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final language =
        ref.watch(selectedChildProvider.select((c) => c?.language)) ??
        context.locale.languageCode;
    final strings = ref.watch(gameStringsProvider(language));

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: TrainSky()),
          SafeArea(
            child: strings.when(
              loading: () => const LoadingView(),
              error: (_, _) => EmptyState(message: 'games.load_error'.tr()),
              data: _content,
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(GameStrings strings) {
    final theme = Theme.of(context);
    final profile = ref.watch(countingProfileProvider);
    final item = ref.watch(countItemProvider);
    final direction = strings.language == 'ar'
        ? TextDirection.rtl
        : TextDirection.ltr;
    final size = MediaQuery.sizeOf(context);
    // Petit écran (ou téléphone en paysage) : la locomotive rétrécit pour
    // laisser la place aux wagons.
    final locoWidth = min(
      size.shortestSide * 0.55,
      size.height * 0.24,
    ).clamp(110.0, 300.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => context.go(AppRoutes.counting),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: TrainColors.ink,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  'games.counting.discover'.tr(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: TrainColors.violetDeep,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'games.listen_again'.tr(),
                onPressed: _sayNumber,
                style: IconButton.styleFrom(
                  backgroundColor: TrainColors.violet,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Milestones(current: _number, limit: _limit),
          const SizedBox(height: 10),
          Semantics(
            button: true,
            label: strings.numberWord(_number),
            child: GestureDetector(
              onTap: _sayNumber,
              child: Locomotive(
                width: locoWidth,
                label: Text(
                  strings.digits(_number, profile),
                  style: const TextStyle(
                    fontSize: 90,
                    fontWeight: FontWeight.w800,
                    color: TrainColors.violetDark,
                    height: 1.05,
                  ),
                ),
              ),
            ),
          ),
          Text(
            strings.numberWord(_number),
            textDirection: direction,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: TrainColors.violetDeep,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ObjectTrain(
              key: ValueKey(_number),
              count: _number,
              item: item,
              lit: _counted.keys.toSet(),
              numbers: {
                for (final MapEntry(:key, :value) in _counted.entries)
                  key: strings.digits(value, profile),
              },
              onTapItem: _touch,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const CountingMascot(size: 64),
              const SizedBox(width: 10),
              Flexible(
                child: SpeechBubble(
                  title: _said ?? strings.numberWord(_number),
                  subtitle: strings.get('counting.touch_each'),
                  textDirection: direction,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ArrowButton(
                  label: strings.get('counting.previous'),
                  icon: Icons.arrow_back_rounded,
                  filled: false,
                  onPressed: _number > 1 ? () => _go(-1) : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _ArrowButton(
                  label: strings.get('counting.next'),
                  icon: Icons.arrow_forward_rounded,
                  filled: true,
                  iconAfter: true,
                  onPressed: _number < _limit ? () => _go(1) : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Les nombres de 1 à [limit] en petits jalons, le nombre actuel en long.
class _Milestones extends StatelessWidget {
  const _Milestones({required this.current, required this.limit});

  final int current;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final small = limit > 10;
    return ExcludeSemantics(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: small ? 4 : 6,
        runSpacing: 4,
        children: [
          for (var n = 1; n <= limit; n++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: n == current ? (small ? 22 : 36) : (small ? 12 : 22),
              height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: n == current
                    ? TrainColors.violetDark
                    : n < current
                    ? TrainColors.violetLight
                    : Colors.white,
              ),
            ),
        ],
      ),
    );
  }
}

/// « Avant » (blanc) et « Après » (violet), grands et faciles à toucher.
class _ArrowButton extends StatelessWidget {
  const _ArrowButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onPressed,
    this.iconAfter = false,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final bool iconAfter;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final foreground = filled ? Colors.white : TrainColors.violetDark;
    final children = [
      Icon(icon, color: onPressed == null ? null : foreground),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
      ),
    ];
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 68),
        backgroundColor: filled ? TrainColors.violet : Colors.white,
        foregroundColor: foreground,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: iconAfter ? children.reversed.toList() : children,
      ),
    );
  }
}
