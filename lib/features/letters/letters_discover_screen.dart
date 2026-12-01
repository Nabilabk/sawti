import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/seed/letters.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../games/game_strings.dart';
import '../settings/settings_provider.dart';
import 'letters_games.dart';

/// « Découvrir les lettres » : la lettre en grand, un mot qui commence par
/// elle et son image. La voix dit le nom de la lettre, puis le mot. En
/// arabe, les 4 formes de la lettre (isolée, début, milieu, fin).
class LettersDiscoverScreen extends ConsumerStatefulWidget {
  const LettersDiscoverScreen({super.key});

  @override
  ConsumerState<LettersDiscoverScreen> createState() =>
      _LettersDiscoverScreenState();
}

class _LettersDiscoverScreenState extends ConsumerState<LettersDiscoverScreen> {
  static const double _tileWidth = 52;

  final ScrollController _strip = ScrollController();
  int _index = 0;

  String get _language =>
      ref.read(selectedChildProvider)?.language ?? context.locale.languageCode;

  List<LetterSeed> get _letters => lettersOf(_language);
  LetterSeed get _letter => _letters[_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sayAll();
    });
  }

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  void _say(String text) => ref.read(ttsServiceProvider).speak(text, _language);

  /// Le nom de la lettre, puis le mot (la virgule fait une petite pause).
  void _sayAll() => _say('${_letter.name}, ${_letter.word(_language)}');

  void _go(int index) {
    if (index < 0 || index >= _letters.length) return;
    setState(() => _index = index);
    if (_strip.hasClients) {
      final position = _strip.position;
      _strip.animateTo(
        (index * _tileWidth - position.viewportDimension / 2 + _tileWidth / 2)
            .clamp(0.0, position.maxScrollExtent),
        duration: max1ms(
          ref
              .read(settingsProvider)
              .duration(const Duration(milliseconds: 300)),
        ),
        curve: Curves.easeInOut,
      );
    }
    _sayAll();
  }

  @override
  Widget build(BuildContext context) {
    final language =
        ref.watch(selectedChildProvider.select((c) => c?.language)) ??
        context.locale.languageCode;
    final strings = ref.watch(gameStringsProvider(language));

    return TrainPage(
      title: 'games.letters.discover'.tr(),
      onBack: () => context.go(AppRoutes.letters),
      trailing: [
        TrainRoundButton(
          tooltip: 'games.listen_again'.tr(),
          icon: Icons.volume_up_rounded,
          filled: true,
          onPressed: _sayAll,
        ),
      ],
      child: strings.when(
        loading: () => const LoadingView(),
        error: (_, _) => EmptyState(message: 'games.load_error'.tr()),
        data: (strings) => Directionality(
          textDirection: language == 'ar'
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: _content(strings),
        ),
      ),
    );
  }

  Widget _content(GameStrings strings) {
    final language = strings.language;
    final letter = _letter;
    final count = _letters.length;

    final big = _TapCard(
      key: ValueKey('letter_${letter.letter}'),
      label: letter.name,
      onTap: () => _say(letter.name),
      child: LetterGlyph(letter.display(language)),
    );
    final word = _TapCard(
      key: ValueKey('word_${letter.letter}'),
      label: letter.word(language),
      onTap: () => _say(letter.word(language)),
      child: Column(
        children: [
          Expanded(child: Center(child: PictogramImage(letter.image))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _Word(letter: letter.letter, word: letter.word(language)),
          ),
        ],
      ),
    );
    final forms = language == 'ar'
        ? _ArabicForms(letter: letter, strings: strings)
        : null;

    return Column(
      children: [
        SizedBox(
          height: 64,
          child: ListView.builder(
            controller: _strip,
            scrollDirection: Axis.horizontal,
            itemExtent: _tileWidth,
            itemCount: count,
            itemBuilder: (context, i) => _StripLetter(
              letter: _letters[i].letter,
              selected: i == _index,
              onTap: () => _go(i),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Écran large ou bas : côte à côte ; sinon l'un sous l'autre.
              final row = constraints.maxWidth > constraints.maxHeight;
              final low = row && constraints.maxHeight < 300;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 900,
                    maxHeight: 760,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: row
                        ? Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    Expanded(child: big),
                                    if (forms != null && !low) ...[
                                      const SizedBox(height: 10),
                                      forms,
                                    ],
                                  ],
                                ),
                              ),
                              if (forms != null && low) ...[
                                const SizedBox(width: 14),
                                _ArabicForms(
                                  letter: letter,
                                  strings: strings,
                                  square: true,
                                ),
                              ],
                              const SizedBox(width: 14),
                              Expanded(child: word),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(child: big),
                              if (forms != null) ...[
                                const SizedBox(height: 10),
                                forms,
                              ],
                              const SizedBox(height: 14),
                              Expanded(child: word),
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: TrainButton(
                  label: strings.get('counting.previous'),
                  icon: Icons.arrow_back_rounded,
                  filled: false,
                  onPressed: _index > 0 ? () => _go(_index - 1) : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TrainButton(
                  label: strings.get('counting.next'),
                  icon: Icons.arrow_forward_rounded,
                  onPressed: _index + 1 < count ? () => _go(_index + 1) : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Animations coupées : une durée nulle n'est pas permise pour un
/// défilement animé.
Duration max1ms(Duration duration) =>
    Duration(milliseconds: max(1, duration.inMilliseconds));

/// Une grande carte blanche qui parle quand on la touche.
class _TapCard extends StatelessWidget {
  const _TapCard({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: PopOnTap(
        scale: 1.03,
        child: DecoratedBox(
          decoration: trainCard(),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: onTap,
              child: SizedBox.expand(
                child: Padding(padding: const EdgeInsets.all(12), child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le mot, avec sa première lettre en couleur.
class _Word extends StatelessWidget {
  const _Word({required this.letter, required this.word});

  final String letter;
  final String word;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.headlineMedium
        ?.copyWith(color: TrainColors.ink, fontWeight: FontWeight.w800);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: word.substring(0, 1),
            style: const TextStyle(color: TrainColors.violet),
          ),
          TextSpan(text: word.substring(1)),
        ],
      ),
      style: style,
    );
  }
}

/// Les 4 formes d'une lettre arabe, de droite à gauche : sur une ligne, ou
/// deux par deux ([square]) à côté de la lettre sur un écran bas.
class _ArabicForms extends StatelessWidget {
  const _ArabicForms({
    required this.letter,
    required this.strings,
    this.square = false,
  });

  final LetterSeed letter;
  final GameStrings strings;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final forms = letter.arabicForms;
    final tiles = [
      for (final (key, form) in [
        ('isolated', forms.isolated),
        ('initial', forms.initial),
        ('medial', forms.medial),
        ('end', forms.end),
      ])
        Expanded(child: _tile(key, form)),
    ];
    Widget row(List<Widget> children) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: children,
    );
    if (!square) return SizedBox(height: 76, child: row(tiles));
    return SizedBox(
      width: 150,
      child: Column(
        spacing: 8,
        children: [
          Expanded(child: row(tiles.sublist(0, 2))),
          Expanded(child: row(tiles.sublist(2))),
        ],
      ),
    );
  }

  Widget _tile(String key, String form) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: trainCard(color: TrainColors.violetPale, radius: 18),
      child: Column(
        children: [
          Expanded(child: LetterGlyph(form)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              strings.get('letters.forms.$key'),
              style: const TextStyle(
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: TrainColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Une lettre de la bande du haut (52 × 56 px).
class _StripLetter extends StatelessWidget {
  const _StripLetter({
    required this.letter,
    required this.selected,
    required this.onTap,
  });

  final String letter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? TrainColors.violet : Colors.white,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: 24,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : TrainColors.violetDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
