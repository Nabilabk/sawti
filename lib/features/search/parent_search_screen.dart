import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/agenda_event.dart';
import '../../data/models/note.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/models/sentence.dart';
import '../../data/models/story.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/event_repository.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/repositories/sentence_repository.dart';
import '../../data/repositories/story_repository.dart';
import '../notes/notes_screen.dart';
import '../settings/settings_provider.dart';

/// Le texte sans accents, sans majuscules et, en arabe, sans voyelles
/// courtes ni tatweel, avec les formes de alif, ta marbuta et alif maqsura
/// ramenées à une seule : « Médecin » et « medecin », « مَدْرَسَة » et
/// « مدرسه » se retrouvent.
String normalizeForSearch(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    if (_arabicMarks.hasMatch(char)) continue;
    buffer.write(_folded[char] ?? char);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Voyelles courtes (fatha, damma, kasra, sukun, shadda, tanwin), alif
/// suscrit et tatweel.
final RegExp _arabicMarks = RegExp('[ً-ْٰـ]');

const Map<String, String> _folded = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', 'å': 'a', //
  'ç': 'c',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'í': 'i', 'ì': 'i', //
  'ô': 'o', 'ö': 'o', 'ó': 'o', 'ò': 'o', 'õ': 'o', //
  'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u', //
  'ÿ': 'y', 'ñ': 'n', 'œ': 'oe', 'æ': 'ae', '’': "'", //
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', //
  'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي',
};

/// Vrai si [query] (déjà normalisée) est dans l'un des [texts].
bool matchesSearch(String query, Iterable<String> texts) =>
    query.isNotEmpty && texts.any((t) => normalizeForSearch(t).contains(query));

/// Les sortes de résultats, dans l'ordre d'affichage.
enum SearchKind { pictogram, routine, story, sentence, event, note }

/// Un résultat : de quoi l'afficher et l'ouvrir.
class SearchResult {
  const SearchResult({
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.image = '',
    required this.open,
  });

  final SearchKind kind;
  final String title;
  final String subtitle;
  final String image;
  final void Function(BuildContext context) open;
}

/// Les 5 dernières recherches, gardées sur l'appareil.
const String recentSearchesKey = 'parentSearch.recent';
const int maxRecentSearches = 5;

/// Espace parent, « Rechercher » : pictogrammes, routines, histoires,
/// phrases, événements et notes de l'enfant actif. La recherche se fait
/// dans les données déjà sur l'appareil (cache Hive) : elle marche hors
/// ligne.
class ParentSearchScreen extends ConsumerStatefulWidget {
  const ParentSearchScreen({super.key});

  @override
  ConsumerState<ParentSearchScreen> createState() => _ParentSearchScreenState();
}

class _ParentSearchScreenState extends ConsumerState<ParentSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _recent =>
      ref.read(sharedPreferencesProvider).getStringList(recentSearchesKey) ??
      const [];

  void _remember(String text) {
    final query = text.trim();
    if (query.isEmpty) return;
    final normalized = normalizeForSearch(query);
    final list = [
      query,
      for (final old in _recent)
        if (normalizeForSearch(old) != normalized) old,
    ].take(maxRecentSearches).toList();
    ref.read(sharedPreferencesProvider).setStringList(recentSearchesKey, list);
  }

  void _search(String text) {
    _controller
      ..text = text
      ..selection = TextSelection.collapsed(offset: text.length);
    setState(() => _query = text);
  }

  List<SearchResult> _results(String language) {
    final query = normalizeForSearch(_query);
    if (query.isEmpty) return const [];
    final child = ref.watch(selectedChildProvider);
    if (child == null) return const [];
    final ChildKey key = (parentId: child.parentId, childId: child.id);
    final pictograms =
        ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final byId = {for (final p in pictograms) p.id: p};
    String label(Pictogram p) => language == 'ar' ? p.labelAr : p.labelFr;
    final days = DateFormat.MMMEd(context.locale.toString());

    return [
      for (final p in pictograms)
        if (matchesSearch(query, [p.labelFr, p.labelAr]))
          SearchResult(
            kind: SearchKind.pictogram,
            title: label(p),
            image: p.image,
            open: (context) => context.push(AppRoutes.pictograms),
          ),
      for (final Routine r in ref.watch(routinesProvider).value ?? const [])
        if (matchesSearch(query, [
          r.name,
          for (final step in r.steps) ...[
            byId[step.pictogramId]?.labelFr ?? '',
            byId[step.pictogramId]?.labelAr ?? '',
          ],
        ]))
          SearchResult(
            kind: SearchKind.routine,
            title: r.name,
            subtitle: 'search.steps'.tr(args: ['${r.steps.length}']),
            image: r.steps.isEmpty
                ? ''
                : byId[r.steps.first.pictogramId]?.image ?? '',
            open: (context) => context.push(AppRoutes.editRoutine, extra: r),
          ),
      for (final Story s in ref.watch(storiesProvider).value ?? const [])
        if (matchesSearch(query, [
          s.titreFr,
          s.titreAr,
          for (final page in s.pages) ...[page.texteFr, page.texteAr],
        ]))
          SearchResult(
            kind: SearchKind.story,
            title: s.titre(language),
            subtitle: 'stories.pages_count'.tr(
              namedArgs: {'count': '${s.pages.length}'},
            ),
            image: s.cover,
            open: (context) => context.push(AppRoutes.editStory, extra: s),
          ),
      for (final Sentence s in ref.watch(sentencesProvider).value ?? const [])
        if (matchesSearch(query, [s.texteFr, s.texteAr]))
          SearchResult(
            kind: SearchKind.sentence,
            title: s.text(language),
            image: byId[s.pictogramIds.firstOrNull]?.image ?? '',
            open: (context) => context.push(AppRoutes.parentSentences),
          ),
      for (final AgendaEvent e in ref.watch(eventsProvider).value ?? const [])
        if (matchesSearch(query, [e.titleFr, e.titleAr]))
          SearchResult(
            kind: SearchKind.event,
            title: e.title(language),
            subtitle: e.time.isEmpty
                ? days.format(e.day)
                : '${days.format(e.day)} · ${e.time}',
            image: e.pictogram,
            open: (context) => context.push(AppRoutes.agenda),
          ),
      for (final Note n in ref.watch(childNotesProvider(key)).value ?? const [])
        if (matchesSearch(query, [n.text, n.authorName]))
          SearchResult(
            kind: SearchKind.note,
            title: n.text,
            subtitle: '${n.authorName} · ${days.format(n.date)}',
            open: (context) => openNotes(context, key, child.firstName),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    final results = _results(language);
    final muted = ParentTheme.body(15, color: ParentColors.textMuted);
    final recent = _recent;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'search.hint'.tr(),
            border: InputBorder.none,
            filled: false,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'search.clear'.tr(),
                    icon: const Icon(Icons.close),
                    onPressed: () => _search(''),
                  ),
          ),
          onChanged: (text) => setState(() => _query = text),
          onSubmitted: _remember,
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (_query.trim().isEmpty) ...[
                if (recent.isNotEmpty) ...[
                  SectionHeader(title: 'search.recent'.tr()),
                  for (final text in recent)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history),
                      title: Text(text),
                      onTap: () => _search(text),
                    ),
                ] else
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'search.intro'.tr(),
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ),
              ] else if (results.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'search.no_result'.tr(args: [_query.trim()]),
                    textAlign: TextAlign.center,
                    style: muted,
                  ),
                )
              else
                for (final kind in SearchKind.values)
                  if (results.where((r) => r.kind == kind).toList()
                      case final group when group.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SectionHeader(
                      title:
                          '${'search.kind.${kind.name}'.tr()} (${group.length})',
                    ),
                    for (final result in group)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _Leading(result: result),
                        title: Text(
                          result.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: result.subtitle.isEmpty
                            ? null
                            : Text(result.subtitle),
                        onTap: () {
                          _remember(_query);
                          result.open(context);
                        },
                      ),
                  ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Leading extends StatelessWidget {
  const _Leading({required this.result});

  final SearchResult result;

  static const Map<SearchKind, IconData> _icons = {
    SearchKind.pictogram: Icons.image_outlined,
    SearchKind.routine: Icons.checklist_rounded,
    SearchKind.story: Icons.auto_stories_outlined,
    SearchKind.sentence: Icons.chat_bubble_outline_rounded,
    SearchKind.event: Icons.event_outlined,
    SearchKind.note: Icons.sticky_note_2_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ParentColors.pictoBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: result.image.isEmpty
          ? Icon(_icons[result.kind], color: ParentColors.textMuted)
          : ExcludeSemantics(child: PictogramImage(result.image)),
    );
  }
}

/// La barre « Rechercher » en haut de l'espace parent : un appui ouvre
/// l'écran de recherche.
class ParentSearchBar extends StatelessWidget {
  const ParentSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'search.hint'.tr(),
      child: Material(
        color: Colors.white,
        shape: const StadiumBorder(
          side: BorderSide(color: ParentColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.parentSearch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  const Icon(Icons.search, color: ParentColors.textMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'search.hint'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(
                        15,
                        color: ParentColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
