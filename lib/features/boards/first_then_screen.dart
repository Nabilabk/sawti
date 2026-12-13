import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/scanning.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/models/choice_board.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/choice_board_repository.dart';
import '../communication/sentence_state.dart';
import '../counting/train_widgets.dart';
import '../settings/settings_provider.dart';
import 'reward_widgets.dart';
import 'train_page.dart';
import '../../core/widgets/picto_label.dart';

/// Tableau « D'abord / Ensuite », préparé par le parent : une tâche, puis
/// une récompense. L'enfant ne change pas la tâche ; quand elle est finie,
/// il choisit sa récompense s'il y en a plusieurs.
class FirstThenScreen extends ConsumerStatefulWidget {
  const FirstThenScreen({super.key});

  /// Tableaux montrés à l'enfant (les plus récents).
  static const int maxBoards = 5;

  @override
  ConsumerState<FirstThenScreen> createState() => _FirstThenScreenState();
}

class _FirstThenScreenState extends ConsumerState<FirstThenScreen> {
  /// Tableau affiché (le plus récent par défaut).
  String? _boardId;
  bool _done = false;
  String? _rewardId;

  String get _language => context.locale.languageCode;

  String _label(Pictogram p) => _language == 'ar' ? p.labelAr : p.labelFr;

  void _say(String text) => ref.read(ttsServiceProvider).speak(text, _language);

  void _finish(ChoiceBoard board, List<Pictogram> rewards) {
    setState(() => _done = true);
    if (rewards.length == 1) {
      _choose(board, rewards.single);
    } else {
      ref.read(voicePlayerProvider).playSuccess();
      _say('boards.choose_reward'.tr());
    }
  }

  void _choose(ChoiceBoard board, Pictogram reward) {
    if (_rewardId != null) return;
    setState(() => _rewardId = reward.id);
    ref.read(voicePlayerProvider).playApplause();
    _say('boards.now'.tr(args: [_label(reward)]));
    final child = ref.read(selectedChildProvider);
    if (child != null) {
      ref
          .read(choiceBoardRepositoryProvider)
          ?.recordChoice(child.id, board.id, reward.id);
    }
  }

  void _reset([String? boardId]) => setState(() {
    _boardId = boardId ?? _boardId;
    _done = false;
    _rewardId = null;
  });

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(choiceBoardsProvider);
    final byId = {for (final p in ref.watch(allPictogramsProvider)) p.id: p};
    final animation = ref
        .watch(settingsProvider)
        .duration(const Duration(milliseconds: 400));

    List<Pictogram> rewardsOf(ChoiceBoard board) => [
      for (final id in board.optionIds) ?byId[id],
    ];
    final boards = [
      for (final b in state.value ?? const <ChoiceBoard>[])
        if (b.isFirstThen && byId[b.firstId] != null && rewardsOf(b).isNotEmpty)
          b,
    ].take(FirstThenScreen.maxBoards).toList();

    if (boards.isEmpty) {
      return TrainPage(
        title: 'boards.first_then'.tr(),
        bubble: 'boards.first_then_hint'.tr(),
        child: state.isLoading
            ? const LoadingView()
            : EmptyState(
                message: 'boards.first_then_empty'.tr(),
                icon: Icons.looks_two_rounded,
              ),
      );
    }

    final board =
        boards.where((b) => b.id == _boardId).firstOrNull ?? boards.first;
    final first = byId[board.firstId]!;
    final rewards = rewardsOf(board);
    final reward = rewards.where((p) => p.id == _rewardId).firstOrNull;

    final bubble = reward != null
        ? 'boards.now'.tr(args: [_label(reward)])
        : _done
        ? 'boards.choose_reward'.tr()
        : 'boards.sentence'.tr(
            args: [
              _label(first),
              rewards.map(_label).join(' ${'boards.or'.tr()} '),
            ],
          );

    return TrainPage(
      title: 'boards.first_then'.tr(),
      bubble: bubble,
      bubbleHint: _done ? null : 'boards.press_done'.tr(),
      hop: reward != null,
      trailing: [
        TrainRoundButton(
          tooltip: 'boards.listen'.tr(),
          icon: Icons.volume_up_rounded,
          filled: true,
          onPressed: () => _say(bubble),
        ),
      ],
      child: Column(
        children: [
          Expanded(
            child: reward != null
                ? BigChoice(
                    pictogram: reward,
                    label: 'boards.now'.tr(args: [_label(reward)]),
                    againLabel: 'boards.restart'.tr(),
                    onAgain: _reset,
                  )
                : _done
                ? ChoiceGrid(
                    options: rewards,
                    label: _label,
                    animation: animation,
                    onChoose: (p) => _choose(board, p),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: _Slot(
                            number: 1,
                            title: 'boards.first'.tr(),
                            colors: TrainColors.wagons[0],
                            pictograms: [first],
                            label: _label,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 32,
                            color: TrainColors.violet,
                          ),
                        ),
                        Expanded(
                          child: _Slot(
                            number: 2,
                            title: 'boards.then'.tr(),
                            colors: TrainColors.wagons[1],
                            pictograms: rewards,
                            label: _label,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          if (!_done)
            Padding(
              // À droite (en arabe, à gauche) : la place du nuage.
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 96, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SizedBox(
                  width: double.infinity,
                  child: TrainButton(
                    label: 'boards.done'.tr(),
                    icon: Icons.check_rounded,
                    onPressed: () => _finish(board, rewards),
                  ),
                ),
              ),
            ),
          if (!_done && boards.length > 1)
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 96, 12),
                children: [
                  for (final b in boards) ...[
                    ScanTarget(
                      onSelect: () => _reset(b.id),
                      radius: 999,
                      child: Material(
                        color: b.id == board.id
                            ? TrainColors.violetPale
                            : Colors.white,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _reset(b.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Row(
                              children: [
                                SizedBox.square(
                                  dimension: 38,
                                  child: PictogramImage(byId[b.firstId]!.image),
                                ),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: TrainColors.violet,
                                ),
                                for (final p in rewardsOf(b))
                                  SizedBox.square(
                                    dimension: 38,
                                    child: PictogramImage(p.image),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Une grande case en forme de wagon : la tâche, ou les récompenses.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.number,
    required this.title,
    required this.colors,
    required this.pictograms,
    required this.label,
  });

  final int number;
  final String title;

  /// Couleur du wagon et de son ombre.
  final (Color, Color) colors;
  final List<Pictogram> pictograms;
  final String Function(Pictogram p) label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (color, shadow) = colors;
    final short = MediaQuery.sizeOf(context).height < TrainPage.shortHeight;
    const wheel = DecoratedBox(
      decoration: BoxDecoration(
        color: TrainColors.wheel,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: 26),
    );

    Widget picture(Pictogram p, {required bool alone}) => Semantics(
      label: label(p),
      image: true,
      child: Column(
        children: [
          Expanded(child: PictogramImage(p.image)),
          if (alone || !short) ...[
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: PictoLabel(
                label(p),
                style: (alone ? textTheme.headlineSmall : textTheme.titleMedium)
                    ?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: TrainColors.ink,
                    ),
              ),
            ),
          ],
        ],
      ),
    );

    final header = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.white,
            child: Text(
              '$number',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: TrainColors.violetDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: TrainColors.ink,
            ),
          ),
        ],
      ),
    );

    return Column(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [BoxShadow(color: shadow, offset: const Offset(0, 5))],
            ),
            child: Column(
              children: [
                SizedBox(height: short ? 32 : 44, child: header),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(short ? 6 : 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: pictograms.length == 1
                        ? picture(pictograms.single, alone: true)
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              // Large : côte à côte ; étroit : l'une sous
                              // l'autre.
                              final wide =
                                  constraints.maxWidth > constraints.maxHeight;
                              return Flex(
                                direction: wide
                                    ? Axis.horizontal
                                    : Axis.vertical,
                                children: [
                                  for (final p in pictograms)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: picture(p, alone: false),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Écran bas : les roues laissent la place aux images.
        if (!short) ...[
          const SizedBox(height: 2),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [wheel, wheel],
          ),
        ],
      ],
    );
  }
}
