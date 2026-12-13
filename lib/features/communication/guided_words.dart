import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/scanning.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/sentence.dart';
import '../../data/sentence_grammar.dart';
import '../../data/sentence_words.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../settings/settings_provider.dart';
import 'sentence_bar.dart';
import 'sentence_state.dart';

/// La phrase guidée : l'enfant choisit **un seul** mot à chaque étape (qui,
/// action, complément, liaison), et l'écran ne montre que les mots qui
/// peuvent venir après. Toucher « Qui » ou « Action » permet de changer la
/// personne ou l'action sans tout refaire.
class GuidedWords extends ConsumerStatefulWidget {
  const GuidedWords({
    super.key,
    required this.provider,
    required this.language,
    this.sentences = const [],
  });

  final NotifierProvider<SentenceNotifier, List<Pictogram>> provider;

  /// `fr` ou `ar`.
  final String language;

  /// Phrases déjà faites : pour proposer le mot suivant le plus probable.
  final List<Sentence> sentences;

  @override
  ConsumerState<GuidedWords> createState() => _GuidedWordsState();
}

class _GuidedWordsState extends ConsumerState<GuidedWords> {
  /// Étape en cours de changement (« Qui » ou « Action »), ou `null`.
  SentenceStep? _changing;

  /// Groupe choisi (`pronouns`, `persons`…) ; le premier par défaut.
  String? _group;

  void _pick(Pictogram pictogram, List<Pictogram> all, int changeAt) {
    final notifier = ref.read(widget.provider.notifier);
    final int index;
    if (changeAt >= 0) {
      notifier.replaceAt(changeAt, pictogram, all);
      index = changeAt;
    } else {
      if (!notifier.add(pictogram)) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('communication.sentence.full'.tr())),
          );
        return;
      }
      index = ref.read(widget.provider).length - 1;
    }
    setState(() {
      _changing = null;
      _group = null;
    });
    unawaited(_say(pictogram, index));
  }

  /// Dit le mot tel qu'il est dans la phrase (« une pomme », « mangeons »).
  Future<void> _say(Pictogram pictogram, int index) async {
    final player = ref.read(voicePlayerProvider);
    if (pictogram.hasVoice && await player.play(pictogram.audioUrl)) return;
    final words = ref.read(widget.provider);
    if (index >= words.length) return;
    final token = sentenceTokens(words, widget.language)[index];
    final label = widget.language == 'ar'
        ? pictogram.labelAr
        : pictogram.labelFr;
    await ref
        .read(ttsServiceProvider)
        .speak(token.isEmpty ? label : token, widget.language);
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(widget.provider);
    final all = ref.watch(allPictogramsProvider);
    final changing = _changing;
    final changeAt = changing == null ? -1 : firstIndexOf(words, changing);
    final base = changeAt >= 0 ? words.sublist(0, changeAt) : words;
    final next = nextWords(base, all);
    // En changeant l'action, la liaison « et » n'a pas de sens.
    final groups = [
      for (final g in next.groups)
        if (changeAt < 0 || g.id != 'links') g,
    ];
    final group =
        groups.where((g) => g.id == _group).firstOrNull ?? groups.firstOrNull;
    final ids = next.ids;
    final byId = {for (final p in all) p.id: p};
    final suggestions = changeAt >= 0
        ? const <Pictogram>[]
        : [
            for (final id in suggestNext(
              widget.sentences,
              words.isEmpty ? null : words.last.id,
              count: 12,
            ).where(ids.contains).take(3))
              if (byId[id] != null) byId[id]!,
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Steps(
          current: changeAt >= 0 ? changing! : next.step,
          words: words,
          onChange: (step) => setState(() {
            _changing = _changing == step ? null : step;
            _group = null;
          }),
        ),
        if (suggestions.isNotEmpty && words.isNotEmpty)
          _Suggestions(
            words: suggestions,
            label: (p) => _labelOf(base, p),
            onTap: (p) => _pick(p, all, changeAt),
          ),
        if (groups.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                for (final g in groups)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: TrainPill(
                      label: 'communication.groups.${g.id}'.tr(),
                      selected: g.id == group?.id,
                      onTap: () => setState(() => _group = g.id),
                    ),
                  ),
              ],
            ),
          ),
        Padding(
          // En bas : la place du nuage du coin calme.
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          child: group == null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'communication.guided.complete'.tr(),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                )
              : Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final p in group.words)
                      WordTile(
                        key: ValueKey(p.id),
                        pictogram: p,
                        label: _labelOf(base, p),
                        onTap: () => _pick(p, all, changeAt),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Le mot écrit comme il sera dans la phrase (« une pomme »).
  String _labelOf(List<Pictogram> before, Pictogram p) {
    final token = sentenceTokens([...before, p], widget.language).last;
    if (token.isNotEmpty) return token;
    return widget.language == 'ar' ? p.labelAr : p.labelFr;
  }
}

/// Les 4 étapes : Qui → Action → Complément → Et après.
class _Steps extends StatelessWidget {
  const _Steps({
    required this.current,
    required this.words,
    required this.onChange,
  });

  final SentenceStep current;
  final List<Pictogram> words;

  /// Changer la personne ou l'action déjà choisie.
  final ValueChanged<SentenceStep> onChange;

  static const _colors = {
    SentenceStep.who: roleSubject,
    SentenceStep.action: roleVerb,
    SentenceStep.complement: roleObject,
    SentenceStep.link: roleLink,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          for (final step in SentenceStep.values) ...[
            if (step.index > 0)
              const Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: TrainColors.violetLight,
              ),
            Expanded(child: _step(context, step)),
          ],
        ],
      ),
    );
  }

  Widget _step(BuildContext context, SentenceStep step) {
    final color = sentenceRoleColor(_colors[step]!);
    final active = step == current;
    final changeable =
        (step == SentenceStep.who || step == SentenceStep.action) &&
        firstIndexOf(words, step) >= 0;
    return ScanTarget(
      onSelect: changeable ? () => onChange(step) : null,
      radius: 16,
      child: Semantics(
        button: changeable,
        selected: active,
        child: InkWell(
          onTap: changeable ? () => onChange(step) : null,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: active ? color : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color, width: 2),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  if (changeable && !active) ...[
                    const Icon(
                      Icons.edit_rounded,
                      size: 16,
                      color: TrainColors.ink,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    'communication.steps.${step.name}'.tr(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: TrainColors.ink,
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

/// Les mots que l'enfant choisit souvent après celui-ci.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.words,
    required this.label,
    required this.onTap,
  });

  final List<Pictogram> words;
  final String Function(Pictogram p) label;
  final ValueChanged<Pictogram> onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          const Icon(Icons.star_rounded, color: TrainColors.star),
          const SizedBox(width: 6),
          for (final p in words)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ScanTarget(
                onSelect: () => onTap(p),
                radius: 999,
                child: Material(
                  color: TrainColors.cream,
                  shape: const StadiumBorder(
                    side: BorderSide(color: TrainColors.star, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTap(p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 36,
                            child: PictogramImage(p.image),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            label(p),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: TrainColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Un mot à toucher : carte blanche, image sur un fond de la couleur de
/// son rôle (jaune : qui, vert : action, orange : complément…).
class WordTile extends ConsumerWidget {
  const WordTile({
    super.key,
    required this.pictogram,
    required this.label,
    required this.onTap,
  });

  final Pictogram pictogram;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final size = settings.tailleImages.pixels;
    final color = sentenceRoleColor(sentenceRoleOf(pictogram));
    return ScanTarget(
      onSelect: onTap,
      radius: 22,
      child: Semantics(
        button: true,
        label: label,
        child: PopOnTap(
          child: Container(
            width: size + 28,
            decoration: trainCard(radius: 22),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: size + 12,
                        height: size + 12,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: PictogramImage(pictogram.image),
                      ),
                      // « Pictogrammes seuls » : pas de mot sous l'image.
                      if (!settings.pictosSeuls) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 28,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: TrainColors.ink,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
