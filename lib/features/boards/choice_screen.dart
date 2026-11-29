import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../settings/settings_provider.dart';
import 'reward_widgets.dart';
import 'train_page.dart';

/// Tableau de choix « Je choisis », côté enfant : les 2 à 4 options
/// préparées par le parent. L'enfant touche son choix : il s'agrandit, la
/// voix dit « Je choisis… », puis le choix s'affiche en grand pour le
/// montrer à l'adulte.
class ChoiceScreen extends ConsumerStatefulWidget {
  const ChoiceScreen({super.key});

  @override
  ConsumerState<ChoiceScreen> createState() => _ChoiceScreenState();
}

class _ChoiceScreenState extends ConsumerState<ChoiceScreen> {
  /// Tableau affiché (le plus récent par défaut).
  String? _boardId;

  /// Option choisie, ou `null`.
  Pictogram? _chosen;

  /// Le choix est montré en grand.
  bool _showBig = false;

  String get _language => context.locale.languageCode;

  String _label(Pictogram p) => _language == 'ar' ? p.labelAr : p.labelFr;

  Future<void> _choose(ChoiceBoard board, Pictogram option) async {
    if (_chosen != null) return;
    setState(() => _chosen = option);
    ref.read(voicePlayerProvider).playSuccess();
    await ref
        .read(ttsServiceProvider)
        .speak('boards.i_choose'.tr(args: [_label(option)]), _language);
    final child = ref.read(selectedChildProvider);
    if (child != null) {
      await ref
          .read(choiceBoardRepositoryProvider)
          ?.recordChoice(child.id, board.id, option.id);
    }
    final pause = ref
        .read(settingsProvider)
        .duration(const Duration(milliseconds: 700));
    await Future<void>.delayed(pause);
    if (mounted) setState(() => _showBig = true);
  }

  void _again() => setState(() {
    _chosen = null;
    _showBig = false;
  });

  @override
  Widget build(BuildContext context) {
    final boards = ref.watch(choiceBoardsProvider);
    final all = ref.watch(allPictogramsProvider);
    final byId = {for (final p in all) p.id: p};
    final animation = ref
        .watch(settingsProvider)
        .duration(const Duration(milliseconds: 350));

    Widget body;
    // Les tableaux « D'abord / Ensuite » ont leur propre écran.
    final list = [
      for (final b in boards.value ?? const <ChoiceBoard>[])
        if (!b.isFirstThen) b,
    ];
    if (boards.isLoading && list.isEmpty) {
      body = const LoadingView();
    } else if (list.isEmpty) {
      body = EmptyState(
        message: 'boards.choice_empty'.tr(),
        icon: Icons.touch_app_outlined,
      );
    } else {
      final board =
          list.where((b) => b.id == _boardId).firstOrNull ?? list.first;
      final options = [
        for (final id in board.optionIds)
          if (byId[id] != null) byId[id]!,
      ];
      final chosen = _chosen;

      if (_showBig && chosen != null) {
        body = BigChoice(
          pictogram: chosen,
          label: 'boards.i_choose'.tr(args: [_label(chosen)]),
          onAgain: _again,
        );
      } else {
        body = Column(
          children: [
            if (list.length > 1)
              SizedBox(
                height: 72,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  children: [
                    for (final b in list) ...[
                      ChoiceChip(
                        selected: b.id == board.id,
                        onSelected: (_) => setState(() {
                          _boardId = b.id;
                          _chosen = null;
                        }),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final id in b.optionIds.take(4))
                              if (byId[id] != null)
                                SizedBox.square(
                                  dimension: 32,
                                  child: PictogramImage(byId[id]!.image),
                                ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            Expanded(
              child: ChoiceGrid(
                options: options,
                label: _label,
                animation: animation,
                chosenId: chosen?.id,
                onChoose: (option) => _choose(board, option),
              ),
            ),
          ],
        );
      }
    }

    final chosen = _chosen;
    return TrainPage(
      title: 'boards.choice'.tr(),
      bubble: list.isEmpty
          ? 'boards.choice'.tr()
          : chosen == null
          ? 'boards.ask_choice'.tr()
          : 'boards.i_choose'.tr(args: [_label(chosen)]),
      bubbleHint: list.isEmpty
          ? 'boards.choice_hint'.tr()
          : chosen == null
          ? 'boards.touch_one'.tr()
          : _showBig
          ? 'boards.show_adult'.tr()
          : null,
      hop: chosen != null,
      trailing: [
        if (list.isNotEmpty && chosen == null)
          TrainRoundButton(
            tooltip: 'boards.listen'.tr(),
            icon: Icons.volume_up_rounded,
            filled: true,
            onPressed: () => ref
                .read(ttsServiceProvider)
                .speak('boards.ask_choice'.tr(), _language),
          ),
      ],
      child: body,
    );
  }
}
