import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/models/sentence.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/sentence_repository.dart';
import '../library/share_template_dialog.dart';
import '../parent/space/parent_space_widgets.dart';
import 'guided_words.dart';
import 'sentence_bar.dart';
import 'sentence_state.dart';

/// Espace parent, « Phrases prêtes » : le parent prépare des phrases
/// (« J'ai besoin d'aide ») qui apparaissent dans les favoris de l'enfant,
/// et voit les phrases que l'enfant utilise le plus.
class ParentSentencesScreen extends ConsumerWidget {
  const ParentSentencesScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    ref.read(parentSentenceDraftProvider.notifier).clear();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => const _SentenceComposer(),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Sentence sentence,
  ) async {
    final language = context.locale.languageCode;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'communication.parent.delete_title'.tr(
            args: [sentence.text(language)],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('common.delete'.tr()),
          ),
        ],
      ),
    );
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(sentenceRepositoryProvider);
    if (confirmed != true || child == null || repository == null) return;
    await repository.deleteSentence(child.id, sentence);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final all = ref.watch(allPictogramsProvider);
    final sentences = ref.watch(sentencesProvider).value ?? const <Sentence>[];
    final language = context.locale.languageCode;
    final ready = sentences.where((s) => s.fromParent).toList();
    final childOwn = sentences
        .where((s) => !s.fromParent && s.useCount > 0)
        .take(10)
        .toList();

    Widget tile(
      Sentence sentence, {
      bool canDelete = false,
      bool canShare = false,
    }) {
      final repository = ref.read(sentenceRepositoryProvider);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SentenceChip(
          sentence: sentence,
          pictograms: sentence.resolve(all),
          language: language,
          onTap: () => ref
              .read(sentenceActionsProvider)
              .read(sentence.resolve(all), language, (_) {}, record: false),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (sentence.useCount > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: ParentChip(
                    icon: Icons.replay,
                    label: '${sentence.useCount}',
                  ),
                ),
              IconButton(
                tooltip: sentence.favorite
                    ? 'communication.sentence.unfavorite'.tr()
                    : 'communication.sentence.favorite'.tr(),
                color: Colors.redAccent,
                icon: Icon(
                  sentence.favorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                ),
                onPressed: child == null || repository == null
                    ? null
                    : () => repository.setFavorite(
                        child.id,
                        sentence,
                        !sentence.favorite,
                      ),
              ),
              if (canShare)
                IconButton(
                  tooltip: 'library.share.action'.tr(),
                  icon: const Icon(Icons.ios_share_rounded),
                  onPressed: () =>
                      shareSentenceAsTemplate(context, ref, sentence),
                ),
              if (canDelete)
                IconButton(
                  tooltip: 'common.delete'.tr(),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(context, ref, sentence),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(),
      body: ParentPage(
        children: [
          PageHeader(
            title: 'communication.parent.title'.tr(),
            subtitle: 'communication.parent.subtitle'.tr(),
            action: child == null
                ? null
                : FilledButton.icon(
                    onPressed: () => _create(context, ref),
                    icon: const Icon(Icons.add, size: 20),
                    label: Text('communication.parent.new'.tr()),
                  ),
          ),
          const SizedBox(height: 20),
          SectionHeader(title: 'communication.parent.ready'.tr()),
          const SizedBox(height: 8),
          if (ready.isEmpty)
            Text(
              'communication.parent.ready_empty'.tr(),
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            ),
          for (final sentence in ready)
            tile(sentence, canDelete: true, canShare: true),
          const SizedBox(height: 20),
          SectionHeader(title: 'communication.parent.child_sentences'.tr()),
          const SizedBox(height: 8),
          if (childOwn.isEmpty)
            Text(
              'communication.parent.child_empty'.tr(),
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            ),
          for (final sentence in childOwn) tile(sentence, canDelete: true),
        ],
      ),
    );
  }
}

/// Le parent compose une phrase avec les pictogrammes de l'enfant, puis
/// l'enregistre : elle va directement dans les favoris de l'enfant.
class _SentenceComposer extends ConsumerStatefulWidget {
  const _SentenceComposer();

  @override
  ConsumerState<_SentenceComposer> createState() => _SentenceComposerState();
}

class _SentenceComposerState extends ConsumerState<_SentenceComposer> {
  bool _saving = false;

  Future<void> _save() async {
    final words = ref.read(parentSentenceDraftProvider);
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(sentenceRepositoryProvider);
    if (words.isEmpty || child == null || repository == null) return;
    setState(() => _saving = true);
    try {
      await repository.saveParentSentence(child.id, Sentence.of(words));
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('communication.parent.save_error'.tr())),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    final words = ref.watch(parentSentenceDraftProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('communication.parent.new'.tr()),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: FilledButton(
              onPressed: words.isEmpty || _saving ? null : _save,
              child: Text('communication.parent.save'.tr()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SentenceBar(
                provider: parentSentenceDraftProvider,
                language: language,
                record: false,
              ),
              GuidedWords(
                provider: parentSentenceDraftProvider,
                language: language,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
