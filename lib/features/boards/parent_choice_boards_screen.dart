import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/choice_board.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/choice_board_repository.dart';
import '../communication/sentence_state.dart';
import '../library/share_template_dialog.dart';
import '../parent/space/parent_space_widgets.dart';
import 'reward_widgets.dart';

/// Espace parent, « Tableaux » : préparer les tableaux « Je choisis » (2 à
/// 4 options) et « D'abord / Ensuite » (une tâche, puis des récompenses),
/// et voir les choix préférés de l'enfant.
class ParentChoiceBoardsScreen extends ConsumerWidget {
  const ParentChoiceBoardsScreen({super.key});

  Future<void> _edit(
    BuildContext context, {
    ChoiceBoard? board,
    bool firstThen = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (context) => _BoardEditor(
        board: board,
        firstThen: board?.isFirstThen ?? firstThen,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final boards = ref.watch(choiceBoardsProvider).value ?? const [];
    final history = ref.watch(choiceHistoryProvider).value ?? const [];
    final all = ref.watch(allPictogramsProvider);
    final byId = {for (final p in all) p.id: p};
    final arabic = context.locale.languageCode == 'ar';
    String label(Pictogram p) => arabic ? p.labelAr : p.labelFr;
    final favorites = favoriteChoices(history).take(6).toList();

    return Scaffold(
      appBar: AppBar(),
      body: ParentPage(
        children: [
          PageHeader(
            title: 'boards.parent.title'.tr(),
            subtitle: 'boards.parent.subtitle'.tr(),
          ),
          for (final (firstThen, title, empty) in [
            (true, 'boards.first_then', 'boards.parent.first_then_empty'),
            (false, 'boards.choice', 'boards.parent.boards_empty'),
          ]) ...[
            const SizedBox(height: 20),
            SectionHeader(
              title: title.tr(),
              action: child == null ? null : 'boards.parent.new'.tr(),
              onAction: () => _edit(context, firstThen: firstThen),
            ),
            const SizedBox(height: 8),
            if (!boards.any((b) => b.isFirstThen == firstThen))
              Text(
                empty.tr(),
                style: ParentTheme.body(14, color: ParentColors.textMuted),
              ),
            for (final board in boards)
              if (board.isFirstThen == firstThen)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ParentCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (byId[board.firstId] case final first?) ...[
                                _Thumb(pictogram: first, label: label(first)),
                                const Icon(Icons.arrow_forward_rounded),
                              ],
                              for (final id in board.optionIds)
                                if (byId[id] case final p?)
                                  _Thumb(pictogram: p, label: label(p)),
                            ],
                          ),
                        ),
                        if (board.isFirstThen)
                          IconButton(
                            tooltip: 'library.share.action'.tr(),
                            icon: const Icon(Icons.ios_share_rounded),
                            onPressed: () =>
                                shareFirstThenAsTemplate(context, ref, board),
                          ),
                        IconButton(
                          tooltip: 'common.edit'.tr(),
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(context, board: board),
                        ),
                        IconButton(
                          tooltip: 'common.delete'.tr(),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: child == null
                              ? null
                              : () => ref
                                    .read(choiceBoardRepositoryProvider)
                                    ?.deleteBoard(child.id, board.id),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 20),
          SectionHeader(title: 'boards.parent.favorites'.tr()),
          const SizedBox(height: 8),
          if (favorites.isEmpty)
            Text(
              'boards.parent.history_empty'.tr(),
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            ),
          for (final entry in favorites)
            if (byId[entry.key] != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SizedBox.square(
                  dimension: 44,
                  child: PictogramImage(byId[entry.key]!.image),
                ),
                title: Text(label(byId[entry.key]!)),
                trailing: ParentChip(
                  icon: Icons.touch_app_outlined,
                  label: 'boards.parent.times'.tr(args: ['${entry.value}']),
                ),
              ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 12),
            SectionHeader(title: 'boards.parent.recent'.tr()),
            const SizedBox(height: 8),
            for (final choice in history.take(10))
              if (byId[choice.pictogramId] != null)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox.square(
                    dimension: 32,
                    child: PictogramImage(byId[choice.pictogramId]!.image),
                  ),
                  title: Text(label(byId[choice.pictogramId]!)),
                  subtitle: Text(
                    DateFormat.MMMEd(context.locale.toString())
                        .add_Hm()
                        .format(choice.date),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.pictogram, required this.label});

  final Pictogram pictogram;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(dimension: 56, child: PictogramImage(pictogram.image)),
      Text(label, style: ParentTheme.body(12)),
    ],
  );
}

/// Créer ou modifier un tableau : 2 à 4 options, ou une tâche et 1 à 4
/// récompenses ([firstThen]).
class _BoardEditor extends ConsumerStatefulWidget {
  const _BoardEditor({this.board, required this.firstThen});

  final ChoiceBoard? board;
  final bool firstThen;

  @override
  ConsumerState<_BoardEditor> createState() => _BoardEditorState();
}

class _BoardEditorState extends ConsumerState<_BoardEditor> {
  late List<String> _options = [...?widget.board?.optionIds];
  late List<String> _first = [
    if (widget.board case final b? when b.isFirstThen) b.firstId,
  ];
  bool _saving = false;
  bool _failed = false;

  ChoiceBoard get _board => ChoiceBoard(
    id: widget.board?.id ?? '',
    optionIds: _options,
    firstId: _first.firstOrNull ?? '',
    createdAt: widget.board?.createdAt ?? DateTime.now(),
  );

  Future<void> _save() async {
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(choiceBoardRepositoryProvider);
    if (child == null || repository == null) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await repository.saveBoard(child.id, _board);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = _board.isValid && (!widget.firstThen || _board.isFirstThen);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.firstThen
                  ? 'boards.first_then'.tr()
                  : 'boards.choice'.tr(),
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              widget.firstThen
                  ? 'boards.parent.first_then_hint'.tr()
                  : 'boards.parent.options_hint'.tr(),
              style: ParentTheme.body(13, color: ParentColors.textMuted),
            ),
            if (widget.firstThen) ...[
              const SizedBox(height: 16),
              Text('boards.parent.task'.tr(), style: textTheme.titleSmall),
              const SizedBox(height: 8),
              PictogramChips(
                ids: _first,
                max: 1,
                addLabel: 'boards.parent.add_task'.tr(),
                onChanged: (ids) => setState(() => _first = ids),
              ),
              const SizedBox(height: 16),
              Text('boards.parent.rewards'.tr(), style: textTheme.titleSmall),
            ],
            const SizedBox(height: 8),
            PictogramChips(
              ids: _options,
              max: ChoiceBoard.maxOptions,
              pleasantFirst: true,
              addLabel: widget.firstThen
                  ? 'boards.parent.add_reward'.tr()
                  : null,
              onChanged: (ids) => setState(() => _options = ids),
            ),
            if (_failed) ...[
              const SizedBox(height: 12),
              Text(
                'boards.parent.save_error'.tr(),
                style: ParentTheme.body(14, color: ParentColors.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: valid && !_saving ? _save : null,
              child: Text('boards.parent.save'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
