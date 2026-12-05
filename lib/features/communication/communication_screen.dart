import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/sentence.dart';
import '../../data/models/pictogram_category.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/sentence_repository.dart';
import '../../data/sentence_grammar.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../parent/category_widgets.dart';
import '../settings/settings_provider.dart';
import 'guided_words.dart';
import 'sentence_bar.dart';
import 'sentence_state.dart';
import 'write_tab.dart';

/// Les trois façons d'utiliser « Parler ».
enum _Mode {
  /// Construire une phrase, un mot à la fois.
  guided,

  /// Les phrases gardées.
  favorites,

  /// Toutes les images : un appui dit le mot tout de suite.
  all,

  /// Un clavier pour écrire un mot (si le parent l'a activé).
  write,
}

/// « Parler » : l'enfant construit une phrase guidée (qui, action,
/// complément, liaison), la modifie, l'entend lue en entier et retrouve
/// ses phrases favorites. Il peut aussi dire un seul mot.
class CommunicationScreen extends ConsumerStatefulWidget {
  const CommunicationScreen({super.key});

  @override
  ConsumerState<CommunicationScreen> createState() =>
      _CommunicationScreenState();
}

class _CommunicationScreenState extends ConsumerState<CommunicationScreen> {
  /// Langue des mots et de la voix des pictogrammes : fr ou ar.
  late String _language = context.locale.languageCode;

  _Mode _mode = _Mode.guided;
  bool _precached = false;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached || ref.read(allPictogramsProvider).isEmpty) return;
    _precached = true;
    // Images en ligne gardées sur l'appareil : elles marchent ensuite sans
    // Internet.
    precachePictograms(context, [
      for (final p in ref.read(allPictogramsProvider)) p.image,
    ]);
  }

  void _toggleLanguage() {
    setState(() => _language = _language == 'fr' ? 'ar' : 'fr');
  }

  /// Une phrase enregistrée touchée : elle remplit le train et est lue.
  void _useSentence(Sentence sentence, List<Pictogram> all) {
    final words = sentence.resolve(all);
    if (words.isEmpty) return;
    ref.read(sentenceProvider.notifier).replace(words);
    ref.read(sentenceActionsProvider).read(words, _language, (_) {});
  }

  Future<void> _toggleFavorite(List<Pictogram> words, Sentence? known) async {
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(sentenceRepositoryProvider);
    if (child == null || repository == null || words.isEmpty) return;
    final sentence = known ?? Sentence.of(words);
    await repository.setFavorite(child.id, sentence, !sentence.favorite);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allPictogramsProvider);
    final sentences = ref.watch(sentencesProvider).value ?? const <Sentence>[];
    final words = ref.watch(sentenceProvider);
    final canWrite = ref.watch(settingsProvider.select((s) => s.ongletEcrire));
    // L'onglet a été masqué par le parent pendant qu'il était ouvert.
    final mode = _mode == _Mode.write && !canWrite ? _Mode.guided : _mode;
    // Nouvelle étape : on revient en haut de la liste des mots.
    ref.listen(sentenceProvider, (_, _) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
    // Parent pas connecté (ou pas encore d'enfant) : comme les autres
    // espaces, on invite l'enfant à demander à un parent.
    final hasChild = ref.watch(selectedChildProvider) != null;
    if (!hasChild) {
      return TrainPage(
        title: 'communication.title'.tr(),
        child: ref.watch(childrenProvider).isLoading
            ? const LoadingView()
            : EmptyState(
                message: 'communication.no_pictograms'.tr(),
                icon: Icons.record_voice_over_rounded,
              ),
      );
    }

    final currentId = words.isEmpty
        ? null
        : Sentence.idFor([for (final w in words) w.id]);
    final known = sentences.where((s) => s.id == currentId).firstOrNull;

    // La mascotte pose la question de l'étape.
    final (bubble, hint) = switch (mode) {
      _Mode.guided => (
        'communication.questions.${nextWords(words, all).question}'.tr(),
        'communication.guided.one'.tr(),
      ),
      _Mode.favorites => ('communication.sentence.favorites'.tr(), null),
      _Mode.all => ('communication.guided.all_hint'.tr(), null),
      _Mode.write => ('communication.write.bubble'.tr(), null),
    };

    final top = [
      // « Toutes les images » dit un mot seul : pas de phrase à construire.
      if (mode != _Mode.all)
        SentenceBar(
          provider: sentenceProvider,
          language: _language,
          favorite: known?.favorite ?? false,
          onToggleFavorite: () => _toggleFavorite(words, known),
        ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(
          children: [
            for (final (m, icon) in [
              (_Mode.guided, Icons.train_rounded),
              (_Mode.favorites, Icons.favorite_rounded),
              (_Mode.all, Icons.grid_view_rounded),
              if (canWrite) (_Mode.write, Icons.keyboard_rounded),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: TrainPill(
                  label: 'communication.modes.${m.name}'.tr(),
                  icon: icon,
                  selected: m == mode,
                  onTap: () => setState(() => _mode = m),
                ),
              ),
          ],
        ),
      ),
    ];

    final content = switch (mode) {
      _Mode.guided => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GuidedWords(
            provider: sentenceProvider,
            language: _language,
            sentences: sentences,
          ),
        ],
      ),
      _Mode.favorites => _Saved(
        sentences: sentences,
        all: all,
        language: _language,
        onUse: (s) => _useSentence(s, all),
      ),
      _Mode.all => _AllWords(all: all, language: _language),
      _Mode.write => WriteTab(language: _language),
    };

    final short = MediaQuery.sizeOf(context).height < TrainPage.shortHeight;

    return TrainPage(
      title: 'communication.title'.tr(),
      bubble: bubble,
      bubbleHint: hint,
      scrollWhenShort: true,
      trailing: [
        Tooltip(
          message: 'common.language'.tr(),
          child: TextButton(
            onPressed: _toggleLanguage,
            style: TextButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: TrainColors.violetDark,
              fixedSize: const Size(64, 48),
              minimumSize: const Size(64, 48),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: const StadiumBorder(),
            ),
            child: Text(_language == 'fr' ? 'FR' : 'AR'),
          ),
        ),
      ],
      // La phrase se construit dans le sens de lecture de sa langue.
      child: Directionality(
        textDirection: _language == 'ar'
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...top,
            if (short)
              content
            else
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(mode),
                  controller: _scroll,
                  child: content,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// « Favoris » : les phrases gardées (cœur) et celles du parent, puis
/// « Mes phrases » : les 5 plus utilisées. Un appui les relit.
class _Saved extends StatelessWidget {
  const _Saved({
    required this.sentences,
    required this.all,
    required this.language,
    required this.onUse,
  });

  final List<Sentence> sentences;
  final List<Pictogram> all;
  final String language;
  final ValueChanged<Sentence> onUse;

  @override
  Widget build(BuildContext context) {
    final favorites = sentences.where((s) => s.favorite).toList();
    final mine = sentences
        .where((s) => s.useCount > 0 && !s.favorite)
        .take(5)
        .toList();

    Widget chip(Sentence sentence) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SentenceChip(
        sentence: sentence,
        pictograms: sentence.resolve(all),
        language: language,
        onTap: () => onUse(sentence),
        trailing: const Icon(
          Icons.volume_up_rounded,
          color: TrainColors.violet,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (favorites.isEmpty)
            SizedBox(
              height: 220,
              child: EmptyState(
                message: 'communication.sentence.favorites_empty'.tr(),
                icon: Icons.favorite_border_rounded,
              ),
            ),
          for (final sentence in favorites) chip(sentence),
          if (mine.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'communication.sentence.my_sentences'.tr(),
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final sentence in mine) chip(sentence),
          ],
        ],
      ),
    );
  }
}

/// « Toutes les images » : le tableau de communication. Un appui dit le
/// mot tout de suite, sans construire de phrase (« j'ai mal »).
class _AllWords extends ConsumerStatefulWidget {
  const _AllWords({required this.all, required this.language});

  final List<Pictogram> all;
  final String language;

  @override
  ConsumerState<_AllWords> createState() => _AllWordsState();
}

class _AllWordsState extends ConsumerState<_AllWords> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final custom = ref.watch(categoriesProvider).value ?? const [];
    final byCategory = groupByCategory(widget.all, custom);
    final categories = byCategory.keys.toList();
    if (categories.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text('communication.no_pictograms'.tr()),
      );
    }
    final category = categories.contains(_category)
        ? _category!
        : categories.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Row(
            children: [
              for (final c in categories)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: TrainPill(
                    label: categoryLabel(context, c, custom),
                    selected: c == category,
                    onTap: () => setState(() => _category = c),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final p in byCategory[category]!)
                WordTile(
                  key: ValueKey(p.id),
                  pictogram: p,
                  label: widget.language == 'ar' ? p.labelAr : p.labelFr,
                  onTap: () => ref
                      .read(voicePlayerProvider)
                      .speakPictogram(p, widget.language),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
