import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/deferred_screen.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/choice_board.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/pictogram_category.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/choice_board_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/repositories/stats_repository.dart';
import '../../data/sentence_words.dart';
import '../boards/pictogram_picker.dart';
import '../communication/sentence_bar.dart' show sentenceRoleColor;
import '../communication/sentence_state.dart';
import '../parent/category_widgets.dart';
import '../parent/space/parent_space_widgets.dart';
import 'card_sheet.dart';
import 'cards_preview_screen.dart' deferred as preview;

/// Espace parent, « Imprimer mes pictogrammes » : des cartes à découper,
/// une routine en bande, « D'abord / Ensuite » ou un tableau de choix, sur
/// des feuilles A4.
class PrintCardsScreen extends ConsumerStatefulWidget {
  const PrintCardsScreen({super.key});

  @override
  ConsumerState<PrintCardsScreen> createState() => _PrintCardsScreenState();
}

class _PrintCardsScreenState extends ConsumerState<PrintCardsScreen> {
  CardTemplate _template = CardTemplate.cards;
  CardSize _size = CardSize.medium;
  CardWords _words = CardWords.both;
  bool _roleBorders = true;

  /// Cartes : catégorie montrée, et ids choisis dans l'ordre.
  String? _category;
  final Set<String> _selected = {};

  String? _routineId;

  /// « D'abord » puis les récompenses ; et les options de « Je choisis ».
  Pictogram? _first;
  List<Pictogram> _then = const [];
  List<Pictogram> _options = const [];

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _toggle(Pictogram picto) {
    if (_selected.contains(picto.id)) {
      setState(() => _selected.remove(picto.id));
    } else if (_selected.length >= CardSheet.maxCards) {
      _message('cards.max'.tr(args: ['${CardSheet.maxCards}']));
    } else {
      setState(() => _selected.add(picto.id));
    }
  }

  /// Toute la catégorie, ou plus rien si elle est déjà entièrement choisie.
  void _toggleAll(List<Pictogram> pictos) {
    final ids = [for (final p in pictos) p.id];
    if (_selected.containsAll(ids)) {
      setState(() => _selected.removeAll(ids));
      return;
    }
    final missing = [
      for (final id in ids)
        if (!_selected.contains(id)) id,
    ];
    final free = CardSheet.maxCards - _selected.length;
    setState(() => _selected.addAll(missing.take(free)));
    if (missing.length > free) {
      _message('cards.max'.tr(args: ['${CardSheet.maxCards}']));
    }
  }

  Future<Pictogram?> _pick() => showPictogramPicker(context, allowNew: false);

  void _useBoard(ChoiceBoard board, Map<String, Pictogram> byId) {
    final options = [for (final id in board.optionIds) ?byId[id]];
    setState(() {
      if (board.isFirstThen) {
        _first = byId[board.firstId];
        _then = options;
      } else {
        _options = options;
      }
    });
  }

  /// Les pictogrammes à imprimer avec le modèle choisi ; vide tant qu'il
  /// manque quelque chose.
  List<Pictogram> _content(Map<String, Pictogram> byId, Routine? routine) {
    switch (_template) {
      case CardTemplate.cards:
        return [for (final id in _selected) ?byId[id]];
      case CardTemplate.routine:
        return [
          for (final step in routine?.steps ?? const <RoutineStep>[])
            ?byId[step.pictogramId],
        ];
      case CardTemplate.firstThen:
        final first = _first;
        return first == null || _then.isEmpty ? const [] : [first, ..._then];
      case CardTemplate.choice:
        return _options.length < ChoiceBoard.minOptions ? const [] : _options;
    }
  }

  void _openPreview(List<Pictogram> content, Routine? routine) {
    final key = ref.read(selectedChildKeyProvider);
    final stats = key == null
        ? null
        : ref.read(statsRepositoryProvider(key.parentId));
    final sheet = CardSheet(
      template: _template,
      cards: [for (final p in content) PrintableCard.of(p)],
      size: _size,
      words: _words,
      roleBorders: _roleBorders,
      title: _template == CardTemplate.routine ? routine?.name ?? '' : '',
      rtl: ref.read(selectedChildProvider)?.language == 'ar',
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParentSpace(
          child: DeferredScreen(
            load: () => preview.loadLibrary(),
            builder: () => preview.CardsPreviewScreen(
              sheet: sheet,
              onPrinted: () {
                if (key == null || stats == null) return;
                unawaited(
                  stats.addPrintedCards(key.childId, sheet.cards.length),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allPictogramsProvider);
    final byId = {for (final p in all) p.id: p};
    final routines = ref.watch(routinesProvider).value ?? const <Routine>[];
    final boards =
        ref.watch(choiceBoardsProvider).value ?? const <ChoiceBoard>[];
    final routine =
        routines.where((r) => r.id == _routineId).firstOrNull ??
        routines.firstOrNull;
    final content = _content(byId, routine);
    final pages = CardSheet(
      template: _template,
      cards: [for (final p in content) PrintableCard.of(p)],
      size: _size,
    ).pageCount;
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return Scaffold(
      appBar: AppBar(title: Text('cards.title'.tr())),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton.icon(
            onPressed: content.isEmpty
                ? null
                : () => _openPreview(content, routine),
            icon: const Icon(Icons.print_outlined),
            label: Text(
              content.isEmpty
                  ? 'cards.preview'.tr()
                  : 'cards.preview_count'.tr(
                      args: ['${content.length}', '$pages'],
                    ),
            ),
          ),
        ),
      ),
      body: ParentPage(
        children: [
          Text(
            'cards.subtitle'.tr(),
            style: ParentTheme.body(15, color: ParentColors.textMuted),
          ),
          const SizedBox(height: 16),
          _Choices<CardTemplate>(
            values: CardTemplate.values,
            selected: _template,
            label: (t) => 'cards.template.${t.name}'.tr(),
            onSelected: (t) => setState(() => _template = t),
          ),
          const SizedBox(height: 20),
          Text('cards.size'.tr(), style: titleStyle),
          const SizedBox(height: 8),
          _Choices<CardSize>(
            values: CardSize.values,
            selected: _size,
            label: (s) => 'cards.centimeters'.tr(args: ['${s.cm}']),
            onSelected: (s) => setState(() => _size = s),
          ),
          const SizedBox(height: 16),
          Text('cards.words'.tr(), style: titleStyle),
          const SizedBox(height: 8),
          _Choices<CardWords>(
            values: CardWords.values,
            selected: _words,
            label: (w) => 'cards.word.${w.name}'.tr(),
            onSelected: (w) => setState(() => _words = w),
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _roleBorders,
            onChanged: (value) => setState(() => _roleBorders = value),
            title: Text('cards.borders'.tr()),
            subtitle: Text('cards.borders_hint'.tr()),
          ),
          if (_roleBorders) const _RoleLegend(),
          const SizedBox(height: 20),
          switch (_template) {
            CardTemplate.cards => _cardsContent(all, titleStyle),
            CardTemplate.routine => _routineContent(routines, routine),
            CardTemplate.firstThen => _firstThenContent(
              boards.where((b) => b.isFirstThen).toList(),
              byId,
              titleStyle,
            ),
            CardTemplate.choice => _choiceContent(
              boards.where((b) => !b.isFirstThen).toList(),
              byId,
              titleStyle,
            ),
          },
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- cartes

  Widget _cardsContent(List<Pictogram> all, TextStyle? titleStyle) {
    final custom =
        ref.watch(categoriesProvider).value ?? const <PictogramCategory>[];
    // Les petits mots aussi (je, veux…) : utiles pour faire des phrases
    // avec des cartes.
    final groups = groupByCategory(all, custom, grammar: true);
    final category = groups.containsKey(_category)
        ? _category
        : groups.keys.firstOrNull;
    final shown = groups[category] ?? const <Pictogram>[];
    final allShown =
        shown.isNotEmpty && _selected.containsAll(shown.map((p) => p.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'cards.selected'.tr(args: ['${_selected.length}']),
                style: titleStyle,
              ),
            ),
            if (_selected.isNotEmpty)
              TextButton(
                onPressed: () => setState(_selected.clear),
                child: Text('cards.clear'.tr()),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final c in groups.keys)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(categoryLabel(context, c, custom)),
                    selected: c == category,
                    onSelected: (_) => setState(() => _category = c),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: shown.isEmpty ? null : () => _toggleAll(shown),
            icon: Icon(
              allShown ? Icons.remove_done_rounded : Icons.done_all_rounded,
            ),
            label: Text(allShown ? 'cards.none_of'.tr() : 'cards.all_of'.tr()),
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 130,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.85,
          ),
          itemCount: shown.length,
          itemBuilder: (context, index) {
            final picto = shown[index];
            return _PictoTile(
              key: ValueKey('print_${picto.id}'),
              picto: picto,
              selected: _selected.contains(picto.id),
              roleBorder: _roleBorders,
              onTap: () => _toggle(picto),
            );
          },
        ),
      ],
    );
  }

  // --------------------------------------------------------------- routine

  Widget _routineContent(List<Routine> routines, Routine? selected) {
    if (routines.isEmpty) {
      return Text(
        'cards.no_routine'.tr(),
        style: ParentTheme.body(15, color: ParentColors.textMuted),
      );
    }
    return Column(
      children: [
        for (final routine in routines)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ParentCard(
              onTap: () => setState(() => _routineId = routine.id),
              child: Row(
                children: [
                  Icon(
                    routine.id == selected?.id
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: ParentColors.ink,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      routine.name,
                      style: ParentTheme.body(16, weight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    'cards.steps'.tr(args: ['${routine.steps.length}']),
                    style: ParentTheme.body(14, color: ParentColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // -------------------------------------------------------------- tableaux

  Widget _savedBoards(List<ChoiceBoard> boards, Map<String, Pictogram> byId) {
    if (boards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'cards.saved_boards'.tr(),
          style: ParentTheme.body(14, color: ParentColors.textMuted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final board in boards)
              ParentCard(
                padding: const EdgeInsets.all(8),
                onTap: () => _useBoard(board, byId),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final id in [
                      if (board.isFirstThen) board.firstId,
                      ...board.optionIds,
                    ])
                      if (byId[id] case final picto?)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: SizedBox.square(
                            dimension: 36,
                            child: PictogramImage(picto.image),
                          ),
                        ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _firstThenContent(
    List<ChoiceBoard> boards,
    Map<String, Pictogram> byId,
    TextStyle? titleStyle,
  ) {
    final first = _first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _savedBoards(boards, byId),
        Text('boards.parent.task'.tr(), style: titleStyle),
        const SizedBox(height: 8),
        _Slots(
          pictos: [?first],
          max: 1,
          onAdd: () async {
            final picked = await _pick();
            if (picked != null && mounted) setState(() => _first = picked);
          },
          onRemove: (_) => setState(() => _first = null),
        ),
        const SizedBox(height: 16),
        Text('boards.parent.rewards'.tr(), style: titleStyle),
        const SizedBox(height: 8),
        _Slots(
          pictos: _then,
          max: ChoiceBoard.maxOptions,
          onAdd: () async {
            final picked = await _pick();
            if (picked != null && mounted) {
              setState(() => _then = [..._then, picked]);
            }
          },
          onRemove: (i) => setState(() => _then = [..._then]..removeAt(i)),
        ),
      ],
    );
  }

  Widget _choiceContent(
    List<ChoiceBoard> boards,
    Map<String, Pictogram> byId,
    TextStyle? titleStyle,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _savedBoards(boards, byId),
        Text('boards.parent.options_hint'.tr(), style: titleStyle),
        const SizedBox(height: 8),
        _Slots(
          pictos: _options,
          max: ChoiceBoard.maxOptions,
          onAdd: () async {
            final picked = await _pick();
            if (picked != null && mounted) {
              setState(() => _options = [..._options, picked]);
            }
          },
          onRemove: (i) =>
              setState(() => _options = [..._options]..removeAt(i)),
        ),
      ],
    );
  }
}

/// Un choix parmi quelques valeurs, sur une ou plusieurs lignes.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          ChoiceChip(
            label: Text(label(value)),
            selected: value == selected,
            onSelected: (_) => onSelected(value),
          ),
      ],
    );
  }
}

/// Ce que veulent dire les couleurs des bords.
class _RoleLegend extends StatelessWidget {
  const _RoleLegend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final role in const [
          roleSubject,
          roleVerb,
          roleObject,
          rolePlace,
          roleAdjective,
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  border: Border.all(color: sentenceRoleColor(role), width: 3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 6),
              Text('cards.role.$role'.tr(), style: ParentTheme.body(13.5)),
            ],
          ),
      ],
    );
  }
}

class _PictoTile extends StatelessWidget {
  const _PictoTile({
    super.key,
    required this.picto,
    required this.selected,
    required this.roleBorder,
    required this.onTap,
  });

  final Pictogram picto;
  final bool selected;
  final bool roleBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = context.locale.languageCode == 'ar'
        ? picto.labelAr
        : picto.labelFr;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? ParentColors.accentSoft : ParentColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: roleBorder
                ? sentenceRoleColor(sentenceRoleOf(picto))
                : ParentColors.border,
            width: roleBorder ? 2.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      Expanded(child: PictogramImage(picto.image)),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ParentTheme.body(13.5),
                      ),
                    ],
                  ),
                ),
              ),
              if (selected)
                const PositionedDirectional(
                  top: 4,
                  end: 4,
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: ParentColors.ink,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les images choisies pour un tableau ; toucher une image la retire.
class _Slots extends StatelessWidget {
  const _Slots({
    required this.pictos,
    required this.max,
    required this.onAdd,
    required this.onRemove,
  });

  final List<Pictogram> pictos;
  final int max;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final arabic = context.locale.languageCode == 'ar';
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (index, picto) in pictos.indexed)
          Tooltip(
            message: 'cards.remove'.tr(),
            child: SizedBox(
              width: 104,
              height: 118,
              child: ParentCard(
                padding: const EdgeInsets.all(8),
                onTap: () => onRemove(index),
                child: Column(
                  children: [
                    Expanded(child: PictogramImage(picto.image)),
                    const SizedBox(height: 4),
                    Text(
                      arabic ? picto.labelAr : picto.labelFr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(13),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (pictos.length < max)
          Semantics(
            button: true,
            label: 'boards.choose_picture'.tr(),
            child: SizedBox(
              width: 104,
              height: 118,
              child: ParentCard(
                onTap: onAdd,
                child: const Center(
                  child: Icon(
                    Icons.add_rounded,
                    size: 34,
                    color: ParentColors.ink,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
