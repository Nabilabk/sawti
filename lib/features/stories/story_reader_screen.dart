import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/models/progress.dart';
import '../../data/models/story.dart';
import '../../data/repositories/story_repository.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../games/game_finish.dart';
import '../settings/settings_provider.dart';

/// Lecture d'une histoire par l'enfant : retrouve l'histoire [storyId]
/// parmi celles de l'enfant actif.
class StoryReaderScreen extends ConsumerWidget {
  const StoryReaderScreen({super.key, required this.storyId});

  final String storyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(storiesProvider);
    final story = stories.value
        ?.where((story) => story.id == storyId)
        .firstOrNull;

    if (story != null && story.pages.isNotEmpty) {
      return StoryReader(story: story);
    }
    return TrainPage(
      title: 'stories.title'.tr(),
      child: stories.isLoading
          ? const LoadingView()
          : EmptyState(
              message: 'stories.not_found'.tr(),
              icon: Icons.menu_book_rounded,
            ),
    );
  }
}

/// Le lecteur : une page par écran (grande image, phrase courte en
/// dessous), lue à voix haute à l'ouverture. Après la dernière page,
/// l'écran « Fin » donne 1 étoile et enregistre la lecture dans les
/// progrès (`type: "histoire"`).
class StoryReader extends ConsumerStatefulWidget {
  const StoryReader({super.key, required this.story});

  final Story story;

  /// Étoiles gagnées en lisant une histoire jusqu'au bout.
  static const int stars = 1;

  @override
  ConsumerState<StoryReader> createState() => _StoryReaderState();
}

class _StoryReaderState extends ConsumerState<StoryReader> {
  final PageController _controller = PageController();
  int _index = 0;
  bool _recorded = false;

  /// Lecture automatique : la page suivante vient seule après la phrase.
  bool _auto = false;

  /// Change à chaque nouvelle lecture : une lecture plus ancienne (page
  /// quittée entre-temps) ne fait plus avancer l'histoire.
  int _readToken = 0;

  // Gardés ici : `ref` ne doit plus servir dans `dispose`.
  late final VoicePlayer _player;
  late final TtsService _tts;

  /// Laisse entendre la page qui tourne avant la phrase.
  static const Duration _turnDelay = Duration(milliseconds: 500);

  /// Lecture automatique : silence après la phrase, et temps minimum sur
  /// une page (utile si le son est coupé).
  static const Duration _pauseAfterSentence = Duration(milliseconds: 1500);
  static const Duration _minPageTime = Duration(seconds: 4);

  List<StoryPage> get _pages => widget.story.pages;

  /// L'écran « Fin » vient après la dernière page.
  bool get _atEnd => _index >= _pages.length;

  @override
  void initState() {
    super.initState();
    _player = ref.read(voicePlayerProvider);
    _tts = ref.read(ttsServiceProvider);
    // Après la première image : `context.locale` est alors disponible.
    WidgetsBinding.instance.addPostFrameCallback((_) => _readPage(0));
  }

  @override
  void dispose() {
    _readToken++;
    _controller.dispose();
    unawaited(_player.stop());
    unawaited(_tts.stop());
    super.dispose();
  }

  /// Lit la phrase de la page [index] : la voix du parent si elle existe,
  /// sinon la synthèse vocale. [afterTurn] : on vient de tourner la page,
  /// on laisse d'abord finir son bruit.
  Future<void> _readPage(int index, {bool afterTurn = false}) async {
    if (!mounted || index >= _pages.length) return;
    final token = ++_readToken;
    final page = _pages[index];
    final language = context.locale.languageCode;
    await _player.stop();
    if (afterTurn) await Future<void>.delayed(_turnDelay);
    if (!mounted || token != _readToken) return;
    if (!(page.hasVoice && await _player.play(page.audioUrl))) {
      await _tts.speak(page.text(language), language);
    }
    if (_auto) await _advanceAfterReading(token, index);
  }

  /// Lecture automatique : attend la fin de la phrase, une petite pause,
  /// puis tourne la page (sauf si l'enfant a changé de page ou mis en
  /// pause entre-temps).
  Future<void> _advanceAfterReading(int token, int index) async {
    final started = DateTime.now();
    await _player.waitUntilDone();
    final spoken = DateTime.now().difference(started);
    final rest = _minPageTime - spoken;
    await Future<void>.delayed(
      rest > _pauseAfterSentence ? rest : _pauseAfterSentence,
    );
    if (!mounted || !_auto || token != _readToken || index != _index) return;
    await _goTo(index + 1);
  }

  void _toggleAuto() {
    setState(() => _auto = !_auto);
    // Reprise : la page en cours a déjà été lue, on passe à la suivante
    // après la pause.
    if (_auto && !_atEnd) {
      unawaited(_advanceAfterReading(++_readToken, _index));
    }
  }

  void _onPageChanged(int index) {
    final turned = index != _index;
    setState(() => _index = index);
    if (index < _pages.length) {
      if (turned) unawaited(_player.playPageTurn());
      unawaited(_readPage(index, afterTurn: turned));
    } else {
      _readToken++;
      setState(() => _auto = false);
      unawaited(_finish());
    }
  }

  Future<void> _goTo(int index) async {
    // Animations coupées dans les réglages : la page change d'un coup.
    final duration = ref
        .read(settingsProvider)
        .duration(const Duration(milliseconds: 450));
    if (duration == Duration.zero) {
      _controller.jumpToPage(index);
    } else {
      await _controller.animateToPage(
        index,
        duration: duration,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  /// Fin de l'histoire : 1 étoile, une seule fois par lecture.
  Future<void> _finish() async {
    if (_recorded) return;
    _recorded = true;
    await _tts.stop();
    unawaited(_player.playApplause());
    final stickers = await recordActivity(
      ref,
      type: progressTypeStory,
      name: widget.story.progressName,
      stars: StoryReader.stars,
    );
    if (!mounted) return;
    await showNewStickers(context, stickers);
  }

  @override
  Widget build(BuildContext context) {
    final animation = ref
        .watch(settingsProvider)
        .duration(const Duration(milliseconds: 250));

    return TrainPage(
      title: widget.story.titre(context.locale.languageCode),
      trailing: [
        if (!_atEnd)
          _AutoPlayButton(playing: _auto, onPressed: _toggleAuto)
        else
          const SizedBox(width: 48),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final arrowSize = constraints.maxWidth < 360
              ? 44.0
              : compact
              ? 56.0
              : 80.0;
          final isLast = _index == _pages.length - 1;

          return Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (!_atEnd)
                      _SideArrow(
                        size: arrowSize,
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'stories.previous'.tr(),
                        onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                      ),
                    Expanded(
                      // Clé : les pages gardent leur place quand les
                      // flèches disparaissent sur l'écran « Fin ».
                      key: const ValueKey('pages'),
                      // En arabe, PageView suit le sens de lecture : les
                      // pages défilent de droite à gauche (et les flèches
                      // s'inversent).
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: _pages.length + 1,
                        onPageChanged: _onPageChanged,
                        itemBuilder: (context, index) => index < _pages.length
                            ? StoryPageView(
                                page: _pages[index],
                                onTap: () => _readPage(index),
                                onReadAgain: () => _readPage(index),
                              )
                            : _StoryEnd(
                                onReadAgain: () {
                                  _recorded = false;
                                  _goTo(0);
                                },
                                // Ouverte depuis une étape de routine ou
                                // l'espace parent : on y revient. Sinon,
                                // liste des histoires.
                                onBack: () => context.canPop()
                                    ? context.pop()
                                    : context.go(AppRoutes.stories),
                              ),
                      ),
                    ),
                    if (!_atEnd)
                      _SideArrow(
                        size: arrowSize,
                        icon: isLast
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        tooltip: isLast
                            ? 'stories.end'.tr()
                            : 'stories.next'.tr(),
                        onPressed: () => _goTo(_index + 1),
                      ),
                  ],
                ),
              ),
              // Au centre, loin du nuage du coin calme (dans le coin).
              if (!_atEnd)
                _PageDots(
                  index: _index,
                  total: _pages.length,
                  animation: animation,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Bouton « Lecture automatique » / « Pause » de la barre du haut : une
/// pastille avec icône et texte (seulement l'icône sur un petit écran).
class _AutoPlayButton extends StatelessWidget {
  const _AutoPlayButton({required this.playing, required this.onPressed});

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final label = playing
        ? 'stories.auto_pause'.tr()
        : 'stories.auto_play'.tr();
    final icon = Icon(
      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
      size: 28,
    );
    if (MediaQuery.sizeOf(context).width < 600) {
      return TrainRoundButton(
        tooltip: label,
        icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        filled: true,
        onPressed: onPressed,
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: TrainColors.violet,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
      ),
      icon: icon,
      label: Text(label),
    );
  }
}

/// Grande flèche ronde sur le côté de la page (comme dans un livre). Elle
/// garde sa place quand elle est désactivée, pour que la page ne bouge pas.
class _SideArrow extends StatelessWidget {
  const _SideArrow({
    required this.size,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final double size;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: size < 64 ? 6 : 16),
      child: Visibility.maintain(
        visible: onPressed != null,
        child: SizedBox.square(
          dimension: size,
          child: IconButton.filled(
            tooltip: tooltip,
            onPressed: onPressed,
            iconSize: size * 0.55,
            style: IconButton.styleFrom(
              backgroundColor: TrainColors.violet,
              foregroundColor: Colors.white,
              elevation: 2,
              shadowColor: Colors.black26,
            ),
            icon: Icon(icon),
          ),
        ),
      ),
    );
  }
}

/// Les points des pages : la page en cours est une pastille allongée, les
/// pages lues sont plus foncées que celles à venir.
class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.index,
    required this.total,
    required this.animation,
  });

  final int index;
  final int total;
  final Duration animation;

  @override
  Widget build(BuildContext context) {
    const primary = TrainColors.violet;
    return Semantics(
      label: 'stories.page_of'.tr(
        namedArgs: {'page': '${index + 1}', 'total': '$total'},
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(96, 4, 96, 20),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < total; i++)
              AnimatedContainer(
                duration: animation,
                curve: Curves.easeOut,
                width: i == index ? 32 : 12,
                height: 12,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: i == index
                      ? primary
                      : primary.withValues(alpha: i < index ? 0.55 : 0.2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Une page telle que l'enfant la voit : une page de livre, avec une
/// grande image et la phrase sur un bandeau doux. En paysage sur un grand
/// écran (tablette), l'image est à côté du texte (à gauche en français, à
/// droite en arabe). Réutilisée par l'aperçu du créateur d'histoire.
/// Toucher la page relit la phrase.
class StoryPageView extends StatelessWidget {
  const StoryPageView({
    super.key,
    required this.page,
    this.onTap,
    this.onReadAgain,
    this.language,
  });

  final StoryPage page;
  final VoidCallback? onTap;

  /// Bouton « Relire » sous la phrase (absent si `null`).
  final VoidCallback? onReadAgain;

  /// Langue de la phrase ; par défaut, celle de l'app.
  final String? language;

  /// Largeur à partir de laquelle un écran en paysage met l'image à côté
  /// du texte.
  static const double sideBySideWidth = 700;

  @override
  Widget build(BuildContext context) {
    final language = this.language ?? context.locale.languageCode;
    final onReadAgain = this.onReadAgain;

    final image = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TrainColors.sky,
        borderRadius: BorderRadius.circular(AppTheme.radius - 4),
      ),
      child: PictogramImage(page.image),
    );

    final sentence = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: TrainColors.violetPale,
        borderRadius: BorderRadius.circular(AppTheme.radius - 4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            page.text(language),
            textAlign: TextAlign.center,
            textDirection: language == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              height: 1.35,
              color: TrainColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (onReadAgain != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: onReadAgain,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: TrainColors.violetDark,
              ),
              icon: const Icon(Icons.replay_rounded),
              label: Text('stories.read_again'.tr()),
            ),
          ],
        ],
      ),
    );

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: DecoratedBox(
          decoration: trainCard(radius: AppTheme.radius + 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sideBySide =
                    constraints.maxWidth >= sideBySideWidth - 64 &&
                    constraints.maxWidth > constraints.maxHeight;
                if (sideBySide) {
                  return Row(
                    key: const ValueKey('story-page-side-by-side'),
                    children: [
                      Expanded(flex: 3, child: image),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 2,
                        child: Center(
                          child: SingleChildScrollView(child: sentence),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    Expanded(child: image),
                    const SizedBox(height: 12),
                    // Phrase longue sur un petit écran : elle défile.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.6,
                      ),
                      child: SingleChildScrollView(child: sentence),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Écran « Fin » : bravo, l'étoile gagnée, relire ou revenir à la liste.
class _StoryEnd extends StatelessWidget {
  const _StoryEnd({required this.onReadAgain, required this.onBack});

  final VoidCallback onReadAgain;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'stories.end'.tr(),
              style: textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: TrainColors.violet,
              ),
            ),
            const SizedBox(height: 16),
            // La mascotte fait la fête, avec l'étoile gagnée.
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountingMascot(size: 104, hop: true),
                SizedBox(width: 12),
                Twinkle(
                  child: Icon(
                    Icons.star_rounded,
                    size: 104,
                    color: TrainColors.star,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('stories.bravo'.tr(), style: textTheme.headlineMedium),
            Text('stories.star_won'.tr(), style: textTheme.titleLarge),
            const SizedBox(height: 32),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                TrainButton(
                  label: 'stories.read_again'.tr(),
                  icon: Icons.replay_rounded,
                  onPressed: onReadAgain,
                ),
                TrainButton(
                  label: 'stories.back_to_list'.tr(),
                  icon: Icons.menu_book_rounded,
                  filled: false,
                  onPressed: onBack,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
