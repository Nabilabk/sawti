import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../../data/sentence_grammar.dart';
import '../../data/sentence_words.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import 'guided_words.dart';
import 'sentence_bar.dart';
import 'sentence_state.dart';

/// Les mots qui peuvent remplacer le mot [index] de [words] : ceux que la
/// phrase accepte à cette place, du même rôle (une action pour une action,
/// une personne pour une personne). Sans mot du même rôle : tous ceux qui
/// vont à cette place.
List<Pictogram> replacementsFor(
  List<Pictogram> words,
  int index,
  List<Pictogram> available,
) {
  if (index < 0 || index >= words.length) return const [];
  final current = words[index];
  final role = sentenceRoleOf(current);
  final seen = <String>{current.id};
  final candidates = [
    for (final group in nextWords(words.sublist(0, index), available).groups)
      for (final word in group.words)
        if (seen.add(word.id)) word,
  ];
  final same = candidates.where((w) => sentenceRoleOf(w) == role).toList();
  return same.isNotEmpty ? same : candidates;
}

/// Toucher un mot de la phrase : le retirer, ou le changer pour un autre
/// mot du même genre (une autre action, une autre personne…).
Future<void> showChangeWordSheet(
  BuildContext context,
  WidgetRef ref, {
  required NotifierProvider<SentenceNotifier, List<Pictogram>> provider,
  required int index,
  required String language,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: trainBackground(context),
    builder: (context) => Directionality(
      textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: _ChangeWord(provider: provider, index: index, language: language),
    ),
  );
}

class _ChangeWord extends ConsumerWidget {
  const _ChangeWord({
    required this.provider,
    required this.index,
    required this.language,
  });

  final NotifierProvider<SentenceNotifier, List<Pictogram>> provider;
  final int index;
  final String language;

  String _label(Pictogram p) => language == 'ar' ? p.labelAr : p.labelFr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(provider);
    if (index >= words.length) return const SizedBox.shrink();
    final word = words[index];
    final available = ref.watch(allPictogramsProvider);
    final choices = replacementsFor(words, index, available);
    final notifier = ref.read(provider.notifier);
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;

    void close() => Navigator.of(context).pop();

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  padding: const EdgeInsets.all(6),
                  decoration: trainCard(radius: 18).copyWith(
                    border: Border.all(
                      color: sentenceRoleColor(sentenceRoleOf(word)),
                      width: 4,
                    ),
                  ),
                  child: PictogramImage(word.image),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _label(word),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: TrainColors.violetDeep,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TrainButton(
              label: 'communication.change.remove'.tr(),
              icon: Icons.delete_outline_rounded,
              filled: false,
              onPressed: () {
                notifier.removeAt(index);
                close();
              },
            ),
            if (choices.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'communication.change.title'.tr(),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final choice in choices)
                    WordTile(
                      key: ValueKey('change_${choice.id}'),
                      pictogram: choice,
                      label: _label(choice),
                      onTap: () {
                        notifier.replaceAt(index, choice, available);
                        ref
                            .read(voicePlayerProvider)
                            .speakPictogram(choice, language);
                        close();
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
