import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/scanning.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/sentence.dart';
import '../../data/sentence_grammar.dart';
import '../../data/sentence_words.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../settings/settings_provider.dart';
import 'change_word_sheet.dart';
import 'sentence_state.dart';

/// Couleur d'un mot selon son rôle dans la phrase, pour aider l'enfant à
/// mettre les mots dans le bon ordre.
Color sentenceRoleColor(String role) {
  return switch (role) {
    roleSubject => const Color(0xFFF2C230), // jaune
    roleVerb => const Color(0xFF6CC188), // vert
    roleObject => const Color(0xFFF2A35E), // orange
    rolePlace => const Color(0xFFB79AE8), // violet
    roleAdjective => const Color(0xFF8EC1EE), // bleu
    roleLink => const Color(0xFFF4A6C0), // rose
    _ => const Color(0xFFC3C9D0), // gris : oui, non, merci…
  };
}

/// Le train de la phrase : une locomotive, puis un wagon par mot, et les
/// boutons Lire, favori, effacer le dernier et tout effacer.
///
/// - un appui sur un wagon relit le mot seul et propose de le retirer ou
///   de le changer pour un autre mot du même genre ;
/// - glisser-déposer pour changer l'ordre ;
/// - glisser un wagon vers le bas pour le retirer.
class SentenceBar extends ConsumerStatefulWidget {
  const SentenceBar({
    super.key,
    required this.provider,
    required this.language,
    this.favorite,
    this.onToggleFavorite,
    this.record = true,
  });

  /// La phrase affichée ([sentenceProvider] ou le brouillon du parent).
  final NotifierProvider<SentenceNotifier, List<Pictogram>> provider;

  /// `fr` ou `ar` : langue de la voix.
  final String language;

  /// La phrase est-elle dans les favoris (`null` : pas de bouton cœur).
  final bool? favorite;
  final VoidCallback? onToggleFavorite;

  /// Enregistrer la lecture (utilisations, progrès) : non pour le parent.
  final bool record;

  @override
  ConsumerState<SentenceBar> createState() => _SentenceBarState();
}

class _SentenceBarState extends ConsumerState<SentenceBar> {
  /// Mot en cours de lecture (agrandi), ou `null`.
  int? _reading;

  late final SentenceActions _actions;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _actions = ref.read(sentenceActionsProvider);
  }

  @override
  void dispose() {
    _actions.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Un mot de plus : on montre le bout du train.
  void _showEnd(Duration duration) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (duration == Duration.zero) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(end, duration: duration, curve: Curves.easeOut);
      }
    });
  }

  void _read() {
    final words = ref.read(widget.provider);
    if (words.isEmpty) return;
    _actions.read(words, widget.language, (index) {
      if (mounted) setState(() => _reading = index);
    }, record: widget.record);
  }

  Future<void> _say(Pictogram word, String token) async {
    final player = ref.read(voicePlayerProvider);
    if (word.hasVoice && await player.play(word.audioUrl)) return;
    await ref.read(ttsServiceProvider).speak(token, widget.language);
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(widget.provider);
    final notifier = ref.read(widget.provider.notifier);
    final settings = ref.watch(settingsProvider);
    final animation = settings.duration(const Duration(milliseconds: 250));
    ref.listen(widget.provider, (before, after) {
      if (after.length > (before?.length ?? 0)) _showEnd(animation);
    });
    final tokens = sentenceTokens(words, widget.language);
    String labelOf(int i) => tokens[i].isNotEmpty
        ? tokens[i]
        : widget.language == 'ar'
        ? words[i].labelAr
        : words[i].labelFr;

    // Une phrase raccourcie pendant la lecture.
    final reading = _reading != null && _reading! < words.length
        ? _reading
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Tablette : une barre plus haute.
        final wide = constraints.maxWidth >= 700;
        final tile = constraints.maxWidth >= 900 ? 104.0 : 80.0;
        final favorite = widget.favorite;

        final strip = SizedBox(
          height: tile + 46,
          child: words.isEmpty
              ? Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Engine(width: tile),
                      const SizedBox(width: 14),
                      Flexible(
                        child: Text(
                          'communication.sentence.hint'.tr(),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: TrainColors.violetDeep,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ],
                  ),
                )
              : ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  scrollController: _scroll,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  header: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 2),
                    child: _Engine(width: tile * 0.8),
                  ),
                  itemCount: words.length,
                  onReorderItem: notifier.move,
                  itemBuilder: (context, index) {
                    final word = words[index];
                    final key = '${word.id}#$index#${words.length}';
                    return ReorderableDelayedDragStartListener(
                      // Clé unique même si le même mot apparaît deux fois.
                      key: ValueKey(key),
                      index: index,
                      child: Dismissible(
                        key: ValueKey('d$key'),
                        direction: DismissDirection.down,
                        onDismissed: (_) => notifier.removeAt(index),
                        child: _WordWagon(
                          pictogram: word,
                          label: labelOf(index),
                          size: tile,
                          reading: reading == index,
                          animation: animation,
                          // Le mot est dit, puis l'enfant peut le retirer
                          // ou le changer pour un autre du même genre.
                          onTap: () {
                            _say(word, labelOf(index));
                            showChangeWordSheet(
                              context,
                              ref,
                              provider: widget.provider,
                              index: index,
                              language: widget.language,
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
        );

        final read = TrainButton(
          label: 'communication.sentence.read'.tr(),
          icon: Icons.volume_up_rounded,
          onPressed: words.isEmpty ? null : _read,
        );
        final tools = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (favorite != null)
              _Tool(
                tooltip: favorite
                    ? 'communication.sentence.unfavorite'.tr()
                    : 'communication.sentence.favorite'.tr(),
                icon: favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: const Color(0xFFE0506E),
                onPressed: words.isEmpty ? null : widget.onToggleFavorite,
              ),
            _Tool(
              tooltip: 'communication.sentence.remove_last'.tr(),
              icon: Icons.backspace_outlined,
              onPressed: words.isEmpty ? null : notifier.removeLast,
            ),
            _Tool(
              tooltip: 'communication.sentence.clear'.tr(),
              icon: Icons.delete_sweep_outlined,
              onPressed: words.isEmpty ? null : notifier.clear,
            ),
          ],
        );
        final text = words.isEmpty ? '' : sentenceText(words, widget.language);

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          decoration: trainCard(),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                strip,
                if (wide)
                  Row(
                    children: [
                      Expanded(child: _SentenceLine(text)),
                      tools,
                      const SizedBox(width: 8),
                      read,
                    ],
                  )
                else ...[
                  if (text.isNotEmpty) _SentenceLine(text),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      tools,
                      const SizedBox(width: 8),
                      Expanded(child: read),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// La phrase écrite en entier, sous le train.
class _SentenceLine extends StatelessWidget {
  const _SentenceLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: TrainColors.violetDeep,
          height: 1.25,
        ),
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = TrainColors.ink,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ScanTarget(
    onSelect: onPressed,
    radius: 999,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: 28,
      color: color,
      icon: Icon(icon),
    ),
  );
}

/// La locomotive, devant le premier mot : elle tire la phrase.
class _Engine extends StatelessWidget {
  const _Engine({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      widthFactor: 1,
      child: Transform.flip(
        flipX: Directionality.of(context) == TextDirection.ltr,
        child: Locomotive(width: width),
      ),
    );
  }
}

/// Un mot dans son wagon (couleur de son rôle), agrandi doucement pendant
/// qu'il est lu.
class _WordWagon extends StatelessWidget {
  const _WordWagon({
    required this.pictogram,
    required this.label,
    required this.size,
    required this.reading,
    required this.animation,
    required this.onTap,
  });

  final Pictogram pictogram;
  final String label;
  final double size;
  final bool reading;
  final Duration animation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = sentenceRoleColor(sentenceRoleOf(pictogram));
    const wheel = DecoratedBox(
      decoration: BoxDecoration(
        color: TrainColors.wheel,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: 12),
    );

    return Semantics(
      button: true,
      label: label,
      child: AnimatedScale(
        scale: reading ? 1.1 : 1,
        duration: animation,
        curve: Curves.easeOut,
        child: GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: size + 10,
                    padding: const EdgeInsets.fromLTRB(5, 5, 5, 3),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(16),
                      border: reading
                          ? Border.all(color: TrainColors.violetDark, width: 3)
                          : null,
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: PictogramImage(pictogram.image),
                          ),
                        ),
                        SizedBox(
                          height: 24,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: TrainColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    wheel,
                    SizedBox(width: size * 0.4),
                    wheel,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Une phrase sous forme de petite bande de pictogrammes et de texte
/// (« Mes phrases », favoris, phrases prêtes du parent).
class SentenceChip extends StatelessWidget {
  const SentenceChip({
    super.key,
    required this.sentence,
    required this.pictograms,
    required this.language,
    required this.onTap,
    this.trailing,
  });

  final Sentence sentence;

  /// Les pictogrammes de la phrase (déjà retrouvés).
  final List<Pictogram> pictograms;
  final String language;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // Le texte suit la grammaire actuelle ; celui enregistré sert quand un
    // pictogramme a été retiré.
    final complete = pictograms.length == sentence.pictogramIds.length;
    return ScanTarget(onSelect: onTap, radius: 22, child: _chip(complete));
  }

  Widget _chip(bool complete) {
    return Container(
      decoration: trainCard(radius: 22),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                for (final p in pictograms.take(4))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 4),
                    child: SizedBox.square(
                      dimension: 40,
                      child: PictogramImage(p.image),
                    ),
                  ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    complete
                        ? sentenceText(pictograms, language)
                        : sentence.text(language),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: TrainColors.ink,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
