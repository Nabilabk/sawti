import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/repositories/child_repository.dart';
import '../games/game_progress_store.dart';
import '../games/game_strings.dart';
import '../settings/settings_provider.dart';
import 'counting.dart';

/// « Découvrir les nombres » : un grand chiffre, le mot écrit et autant
/// d'objets. La voix dit le nombre ; chaque objet touché s'allume et la
/// voix compte « 1, 2, 3… », puis répète le total au dernier.
///
/// Les flèches vont de 1 à 10 ; quand l'enfant a compté les 10 objets du
/// nombre 10, elles vont jusqu'à 20 (gardé sur l'appareil).
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  int _number = 1;
  final Set<int> _lit = {};

  String get _unlockKey =>
      'counting_discover_20_${ref.read(playingChildIdProvider)}';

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
      _lit.clear();
    });
    _sayNumber();
  }

  Future<void> _touch(int index) async {
    if (_lit.contains(index)) return;
    setState(() => _lit.add(index));
    final strings = await _strings;
    final counted = _lit.length;
    if (counted < _number) {
      await _say(strings.numberWord(counted));
      return;
    }
    // Le dernier : la voix dit son numéro puis répète le total.
    await _say(
      '${strings.numberWord(counted)}. '
      '${strings.get('counting.total', {'n': strings.numberWord(_number)})}',
    );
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
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go(AppRoutes.counting)),
        title: Text('games.counting.discover'.tr()),
      ),
      body: SafeArea(
        child: strings.when(
          loading: () => const LoadingView(),
          error: (_, _) => EmptyState(message: 'games.load_error'.tr()),
          data: _content,
        ),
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
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        children: [
          Semantics(
            button: true,
            label: strings.numberWord(_number),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _sayNumber,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    Text(
                      strings.digits(_number, profile),
                      style: theme.textTheme.displayLarge?.copyWith(
                        fontSize: wide ? 140 : 104,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      strings.numberWord(_number),
                      textDirection: direction,
                      style: theme.textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ObjectGroup(
              key: ValueKey(_number),
              count: _number,
              item: item,
              lit: _lit,
              onTapItem: _touch,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            strings.get('counting.touch_each'),
            textAlign: TextAlign.center,
            textDirection: direction,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: BigButton(
                  icon: Icons.arrow_back_rounded,
                  label: strings.get('counting.previous'),
                  onPressed: _number > 1 ? () => _go(-1) : null,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: BigButton(
                  icon: Icons.arrow_forward_rounded,
                  label: strings.get('counting.next'),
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
