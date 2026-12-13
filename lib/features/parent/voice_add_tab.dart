import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../data/arasaac_service.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/seed/base_pictograms.dart';
import '../../data/sentence_words.dart';
import 'category_widgets.dart';
import 'spoken_words.dart';
import 'word_listener.dart';

/// Onglet « Voix » : le parent dit un ou plusieurs mots (« pomme, banane,
/// lait »), l'app cherche chaque mot dans la banque ARASAAC et propose les
/// 6 meilleures images, avec le mot déjà écrit dans les deux langues.
///
/// Sans micro, le parent peut écrire les mots, séparés par des virgules.
class VoiceAddTab extends ConsumerStatefulWidget {
  const VoiceAddTab({super.key, this.category});

  /// Donnée quand **un** pictogramme est attendu : il est renvoyé.
  final String? category;

  /// Images proposées pour chaque mot.
  static const int resultCount = 6;

  @override
  ConsumerState<VoiceAddTab> createState() => _VoiceAddTabState();
}

class _VoiceAddTabState extends ConsumerState<VoiceAddTab>
    with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  late final WordListener _listener = ref.read(wordListenerProvider);

  /// Langue parlée : celle de l'app au départ.
  String? _language;
  late bool _several = widget.category == null;
  late String _category = widget.category ?? addableCategories.first;
  bool _listening = false;
  bool _saving = false;
  List<_WordDraft> _drafts = const [];

  bool get _single => widget.category != null;

  /// Les mots trouvés restent là quand le parent change d'onglet.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    unawaited(_listener.cancel());
    _text.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------------------------------------------------------------- écoute

  Future<void> _listen(String language) async {
    if (_listening) {
      await _listener.stop();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _listening = true);
    var heard = '';
    try {
      if (!await _listener.init()) {
        if (mounted) _message('voice.add.unavailable'.tr());
        return;
      }
      if (!mounted) return;
      heard = await _listener.listen(
        language: language,
        onPartial: (text) {
          if (mounted) setState(() => _text.text = text);
        },
      );
    } catch (error) {
      debugPrint('Écoute impossible : $error');
    } finally {
      if (mounted) setState(() => _listening = false);
    }
    if (!mounted) return;
    if (heard.trim().isEmpty) {
      _message('voice.add.nothing'.tr());
      return;
    }
    _search(heard, language);
  }

  // ------------------------------------------------------------- recherche

  void _search(String text, String language) {
    final words = splitSpokenWords(text, language: language, several: _several);
    if (words.isEmpty) return;
    FocusScope.of(context).unfocus();
    final old = _drafts;
    setState(() {
      // Le parent voit comment ses mots ont été séparés, et peut corriger.
      _text.text = words.join(language == 'ar' ? '، ' : ', ');
      _drafts = [for (final word in words) _WordDraft(word, language)];
    });
    // Après le rebuild : les champs affichés utilisent encore les anciens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in old) {
        draft.dispose();
      }
    });
    for (final draft in _drafts) {
      unawaited(_load(draft));
    }
  }

  Future<void> _load(_WordDraft draft) async {
    setState(() => draft.status = _WordStatus.loading);
    try {
      final results = await ref
          .read(arasaacServiceProvider)
          .search(draft.word, draft.language);
      if (!mounted || !_drafts.contains(draft)) return;
      setState(() {
        draft.results = results.take(VoiceAddTab.resultCount).toList();
        draft.status = draft.results.isEmpty
            ? _WordStatus.notFound
            : _WordStatus.ready;
      });
      if (draft.results.isNotEmpty) await _select(draft, draft.results.first);
    } on ArasaacOfflineException {
      _fail(draft, _WordStatus.offline);
    } catch (error) {
      debugPrint('Recherche de « ${draft.word} » : $error');
      _fail(draft, _WordStatus.error);
    }
  }

  void _fail(_WordDraft draft, _WordStatus status) {
    if (mounted && _drafts.contains(draft)) {
      setState(() => draft.status = status);
    }
  }

  /// Choisit une image et préremplit le mot dans l'autre langue : celui de
  /// l'app s'il y est, sinon celui d'ARASAAC.
  Future<void> _select(_WordDraft draft, ArasaacResult result) async {
    setState(() => draft.selected = result);
    if (draft.otherEdited) return;
    final other = draft.language == 'ar' ? 'fr' : 'ar';
    final known = _appTranslation(draft.word, draft.language);
    final label =
        known ??
        await ref.read(arasaacServiceProvider).labelIn(result.id, other);
    if (!mounted || !_drafts.contains(draft)) return;
    // Une autre image a été touchée entre-temps.
    if (draft.selected != result || draft.otherEdited) return;
    setState(() => draft.other.text = label ?? '');
  }

  static String? _appTranslation(String word, String language) {
    for (final list in [basePictograms, sentenceWords]) {
      for (final Pictogram p in list) {
        final (from, to) = language == 'ar'
            ? (p.labelAr, p.labelFr)
            : (p.labelFr, p.labelAr);
        if (from.toLowerCase() == word && to.isNotEmpty) return to;
      }
    }
    return null;
  }

  // ----------------------------------------------------------------- ajout

  Future<void> _add(List<_WordDraft> drafts) async {
    final repository = ref.read(pictogramRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null || _saving) return;
    setState(() => _saving = true);
    var added = 0;
    var incomplete = 0;
    Pictogram? last;
    try {
      for (final draft in drafts) {
        final image = draft.selected;
        if (image == null || draft.added) continue;
        if (!draft.complete) {
          incomplete++;
          setState(() => draft.showErrors = true);
          continue;
        }
        last = await repository.addPictogramFromUrl(
          childId: child.id,
          labelFr: draft.fr.text.trim(),
          labelAr: draft.ar.text.trim(),
          category: _category,
          imageUrl: image.imageUrl,
        );
        added++;
        if (!mounted) return;
        setState(() => draft.added = true);
      }
    } catch (error) {
      debugPrint('Pictogramme non ajouté : $error');
      if (mounted) _message('parent.addPictogramError'.tr());
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (_single && last != null) return context.pop(last);
    if (incomplete > 0) {
      _message('voice.add.incomplete'.tr());
    } else if (added > 0) {
      _message('voice.add.added'.tr(args: ['$added']));
    }
  }

  void _remove(_WordDraft draft) {
    setState(() => _drafts = [..._drafts]..remove(draft));
    WidgetsBinding.instance.addPostFrameCallback((_) => draft.dispose());
  }

  // --------------------------------------------------------------- affichage

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final language = _language ?? context.locale.languageCode;
    final own = {
      for (final p
          in ref.watch(pictogramsProvider).value ?? const <Pictogram>[])
        p.labelFr.toLowerCase(),
    };
    final ready = [
      for (final draft in _drafts)
        if (draft.selected != null && !draft.added) draft,
    ];

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                (_several ? 'voice.add.hint' : 'voice.add.hint_one').tr(),
                textAlign: TextAlign.center,
                style: ParentTheme.body(15, color: ParentColors.textMuted),
              ),
              const SizedBox(height: 14),
              Center(
                child: SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'fr',
                      label: Text('voice.add.french'.tr()),
                    ),
                    ButtonSegment(
                      value: 'ar',
                      label: Text('voice.add.arabic'.tr()),
                    ),
                  ],
                  selected: {language},
                  onSelectionChanged: _listening
                      ? null
                      : (value) => setState(() => _language = value.first),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: _MicButton(
                  listening: _listening,
                  onTap: () => _listen(language),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                (_listening ? 'voice.add.listening' : 'voice.add.tap').tr(),
                textAlign: TextAlign.center,
                style: ParentTheme.body(15, weight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _text,
                enabled: !_listening,
                textDirection: language == 'ar'
                    ? ui.TextDirection.rtl
                    : ui.TextDirection.ltr,
                textInputAction: TextInputAction.search,
                onSubmitted: (text) => _search(text, language),
                decoration: InputDecoration(
                  labelText: (_several ? 'voice.add.words' : 'voice.add.word')
                      .tr(),
                  suffixIcon: IconButton(
                    tooltip: 'parent.searchLabel'.tr(),
                    icon: const Icon(Icons.search),
                    onPressed: () => _search(_text.text, language),
                  ),
                ),
              ),
              if (!_single)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _several,
                  onChanged: (value) => setState(() => _several = value),
                  title: Text('voice.add.several'.tr()),
                  subtitle: Text('voice.add.several_hint'.tr()),
                ),
              if (_drafts.isNotEmpty) ...[
                const SizedBox(height: 12),
                CategoryField(
                  value: _category,
                  onChanged: (value) => setState(() => _category = value),
                ),
                const SizedBox(height: 16),
                for (final draft in _drafts)
                  Padding(
                    key: ObjectKey(draft),
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _WordCard(
                      draft: draft,
                      alreadyThere:
                          !draft.added &&
                          own.contains(draft.fr.text.trim().toLowerCase()),
                      onSelect: (result) => _select(draft, result),
                      onChanged: () => setState(() {}),
                      onRetry: () => _load(draft),
                      onRemove: () => _remove(draft),
                      onAdd: _saving ? null : () => _add([draft]),
                    ),
                  ),
                if (ready.length > 1 && !_single)
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _add(ready),
                    icon: const Icon(Icons.playlist_add_check_rounded),
                    label: Text(
                      'voice.add.add_all'.tr(args: ['${ready.length}']),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

enum _WordStatus { loading, ready, notFound, offline, error }

/// Un mot entendu : ses images et ses deux étiquettes, modifiables.
class _WordDraft {
  _WordDraft(this.word, this.language) {
    spoken.text = word;
  }

  final String word;

  /// Langue parlée (`fr` ou `ar`).
  final String language;

  /// Le mot dans la langue parlée, et dans l'autre.
  final TextEditingController spoken = TextEditingController();
  final TextEditingController other = TextEditingController();

  TextEditingController get fr => language == 'ar' ? other : spoken;
  TextEditingController get ar => language == 'ar' ? spoken : other;

  _WordStatus status = _WordStatus.loading;
  List<ArasaacResult> results = const [];
  ArasaacResult? selected;

  /// Le parent a écrit lui-même la traduction : on ne la remplace plus.
  bool otherEdited = false;
  bool showErrors = false;
  bool added = false;

  bool get complete => fr.text.trim().isNotEmpty && ar.text.trim().isNotEmpty;

  void dispose() {
    spoken.dispose();
    other.dispose();
  }
}

class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.draft,
    required this.alreadyThere,
    required this.onSelect,
    required this.onChanged,
    required this.onRetry,
    required this.onRemove,
    required this.onAdd,
  });

  final _WordDraft draft;
  final bool alreadyThere;
  final ValueChanged<ArasaacResult> onSelect;
  final VoidCallback onChanged;
  final VoidCallback onRetry;
  final VoidCallback onRemove;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(draft.word, style: ParentTheme.display(18))),
              if (draft.added)
                ParentChip(
                  icon: Icons.check_rounded,
                  label: 'voice.add.done'.tr(),
                  background: ParentColors.greenSoft,
                  foreground: ParentColors.green,
                )
              else
                IconButton(
                  tooltip: 'voice.add.remove'.tr(),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onRemove,
                ),
            ],
          ),
          if (!draft.added) ...[
            const SizedBox(height: 8),
            switch (draft.status) {
              _WordStatus.loading => const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
              _WordStatus.ready => _choices(context),
              _WordStatus.notFound => _problem('voice.add.not_found'.tr()),
              _WordStatus.offline => _problem(
                'parent.searchOffline'.tr(),
                retry: true,
              ),
              _WordStatus.error => _problem(
                'parent.searchError'.tr(),
                retry: true,
              ),
            },
          ],
        ],
      ),
    );
  }

  Widget _problem(String text, {bool retry = false}) => Row(
    children: [
      Expanded(
        child: Text(
          text,
          style: ParentTheme.body(14, color: ParentColors.textMuted),
        ),
      ),
      if (retry)
        TextButton(onPressed: onRetry, child: Text('voice.add.retry'.tr())),
    ],
  );

  Widget _choices(BuildContext context) {
    String? error(TextEditingController controller, String key) =>
        draft.showErrors && controller.text.trim().isEmpty ? key.tr() : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: draft.results.length,
          itemBuilder: (context, index) {
            final result = draft.results[index];
            final selected = result == draft.selected;
            return Semantics(
              button: true,
              selected: selected,
              label: result.keyword,
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: selected ? ParentColors.ink : ParentColors.border,
                    width: selected ? 3 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelect(result),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: PictogramImage(result.imageUrl),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        TextField(
          controller: draft.fr,
          onChanged: (_) {
            if (draft.language == 'ar') draft.otherEdited = true;
            onChanged();
          },
          decoration: InputDecoration(
            labelText: 'parent.wordFrench'.tr(),
            errorText: error(draft.fr, 'parent.wordFrenchRequired'),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: draft.ar,
          textDirection: ui.TextDirection.rtl,
          onChanged: (_) {
            if (draft.language != 'ar') draft.otherEdited = true;
            onChanged();
          },
          decoration: InputDecoration(
            labelText: 'parent.wordArabic'.tr(),
            errorText: error(draft.ar, 'parent.wordArabicRequired'),
          ),
        ),
        if (alreadyThere) ...[
          const SizedBox(height: 8),
          Text(
            'voice.add.already'.tr(),
            style: ParentTheme.body(13.5, color: ParentColors.amber),
          ),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text('voice.add.add_one'.tr()),
          ),
        ),
      ],
    );
  }
}

/// Le gros bouton micro ; rouge pendant l'écoute.
class _MicButton extends StatelessWidget {
  const _MicButton({required this.listening, required this.onTap});

  final bool listening;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: (listening ? 'voice.stop' : 'voice.add.tap').tr(),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: listening ? ParentColors.error : ParentColors.ink,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Icon(
              listening ? Icons.stop_rounded : Icons.mic_rounded,
              size: 44,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
