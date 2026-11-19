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
    return Scaffold(
      appBar: AppBar(title: Text('stories.title'.tr())),
      body: SafeArea(
        child: stories.isLoading
            ? const LoadingView()
            : EmptyState(
                message: 'stories.not_found'.tr(),
                icon: Icons.menu_book_rounded,
              ),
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

  // Gardés ici : `ref` ne doit plus servir dans `dispose`.
  late final VoicePlayer _player;
  late final TtsService _tts;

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
    _controller.dispose();
    unawaited(_player.stop());
    unawaited(_tts.stop());
    super.dispose();
  }

  /// Lit la phrase de la page [index] : la voix du parent si elle existe,
  /// sinon la synthèse vocale.
  Future<void> _readPage(int index) async {
    if (!mounted || index >= _pages.length) return;
    final page = _pages[index];
    final language = context.locale.languageCode;
    if (page.hasVoice && await _player.play(page.audioUrl)) return;
    await _player.stop();
    await _tts.speak(page.text(language), language);
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    if (index < _pages.length) {
      unawaited(_readPage(index));
    } else {
      unawaited(_finish());
    }
  }

  Future<void> _goTo(int index) async {
    final duration = ref
        .read(settingsProvider)
        .duration(const Duration(milliseconds: 400));
    if (duration == Duration.zero) {
      _controller.jumpToPage(index);
    } else {
      await _controller.animateToPage(
        index,
        duration: duration,
        curve: Curves.easeInOut,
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
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.story.titre(context.locale.languageCode)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length + 1,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) => index < _pages.length
                    ? StoryPageView(
                        page: _pages[index],
                        onTap: () => _readPage(index),
                      )
                    : _StoryEnd(
                        onReadAgain: () {
                          _recorded = false;
                          _goTo(0);
                        },
                        // Ouverte depuis une étape de routine ou l'espace
                        // parent : on y revient. Sinon, liste des histoires.
                        onBack: () => context.canPop()
                            ? context.pop()
                            : context.go(AppRoutes.stories),
                      ),
              ),
            ),
            if (!_atEnd)
              _Navigation(
                index: _index,
                total: _pages.length,
                onPrevious: _index > 0 ? () => _goTo(_index - 1) : null,
                onNext: () => _goTo(_index + 1),
              ),
          ],
        ),
      ),
    );
  }
}

/// Une page telle que l'enfant la voit : grande image et phrase dessous.
/// Réutilisée par l'aperçu du créateur d'histoire. Toucher la page relit
/// la phrase.
class StoryPageView extends StatelessWidget {
  const StoryPageView({
    super.key,
    required this.page,
    this.onTap,
    this.language,
  });

  final StoryPage page;
  final VoidCallback? onTap;

  /// Langue de la phrase ; par défaut, celle de l'app.
  final String? language;

  @override
  Widget build(BuildContext context) {
    final language = this.language ?? context.locale.languageCode;
    final text = page.text(language);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                ),
                child: PictogramImage(page.image),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              text,
              textAlign: TextAlign.center,
              textDirection: language == 'ar'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Boutons « précédent » et « suivant » larges, et points des pages.
class _Navigation extends StatelessWidget {
  const _Navigation({
    required this.index,
    required this.total,
    required this.onPrevious,
    required this.onNext,
  });

  final int index;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isLast = index == total - 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Row(
        children: [
          _NavButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'stories.previous'.tr(),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Semantics(
              label: 'stories.page_of'.tr(
                namedArgs: {'page': '${index + 1}', 'total': '$total'},
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < total; i++)
                    Container(
                      width: i == index ? 18 : 12,
                      height: i == index ? 18 : 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= index
                            ? primary
                            : primary.withValues(alpha: 0.25),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _NavButton(
            icon: isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
            tooltip: isLast ? 'stories.end'.tr() : 'stories.next'.tr(),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 88,
      height: 88,
      child: IconButton.filled(
        tooltip: tooltip,
        iconSize: 48,
        onPressed: onPressed,
        icon: Icon(icon),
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
            Text('stories.end'.tr(), style: textTheme.displaySmall),
            const SizedBox(height: 16),
            const Icon(Icons.star_rounded, size: 120, color: Colors.amber),
            const SizedBox(height: 8),
            Text('stories.bravo'.tr(), style: textTheme.headlineMedium),
            Text('stories.star_won'.tr(), style: textTheme.titleLarge),
            const SizedBox(height: 32),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                FilledButton.icon(
                  onPressed: onReadAgain,
                  icon: const Icon(Icons.replay_rounded),
                  label: Text('stories.read_again'.tr()),
                ),
                OutlinedButton.icon(
                  onPressed: onBack,
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text('stories.back_to_list'.tr()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
