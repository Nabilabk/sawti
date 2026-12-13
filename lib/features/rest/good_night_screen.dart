import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/child_avatar.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/models/story.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/repositories/story_repository.dart';
import '../communication/sentence_state.dart';
import '../emergency/my_card_button.dart';
import '../settings/settings_provider.dart';
import 'bedtime.dart';
import 'screensaver.dart';

/// Couleurs de la nuit (les mêmes en thème clair et sombre).
const Color _night = Color(0xFF101833);
const Color _nightCard = Color(0xFF1C2850);
const Color _moon = Color(0xFFF6E7B0);

/// L'histoire proposée ce soir : une histoire qui parle de dormir si
/// l'enfant en a une, sinon une autre chaque soir.
Story? bedtimeStory(List<Story> stories, DateTime now) {
  if (stories.isEmpty) return null;
  const words = ['dorm', 'nuit', 'dodo', 'lit', 'نوم', 'ليل', 'سرير'];
  for (final story in stories) {
    final title = '${story.titreFr} ${story.titreAr}'.toLowerCase();
    if (words.any(title.contains)) return story;
  }
  final day = now.difference(DateTime(now.year)).inDays;
  return stories[day % stories.length];
}

/// La routine du soir (moment `soir`), ou `null`.
Routine? eveningRoutine(List<Routine> routines) {
  for (final routine in routines) {
    if (routine.moment == 'soir' && routine.steps.isNotEmpty) return routine;
  }
  return null;
}

/// Mode « Bonne nuit », à l'heure du coucher choisie par le parent : un
/// écran sombre avec l'avatar de l'enfant, la dernière étape de sa routine
/// du soir et une histoire proposée. Les jeux sont fermés jusqu'au matin ;
/// « Parler » reste toujours ouvert.
class GoodNightScreen extends ConsumerStatefulWidget {
  const GoodNightScreen({super.key});

  @override
  ConsumerState<GoodNightScreen> createState() => _GoodNightScreenState();
}

class _GoodNightScreenState extends ConsumerState<GoodNightScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _stars = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void initState() {
    super.initState();
    if (ref.read(settingsProvider).animationsActives) _stars.repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Montré cette nuit : « Retour » mène ensuite à l'accueil.
      ref.read(bedtimeSeenProvider.notifier).markSeen();
      _sayGoodNight();
    });
  }

  @override
  void dispose() {
    _stars.dispose();
    super.dispose();
  }

  void _sayGoodNight() {
    if (!mounted) return;
    final child = ref.read(selectedChildProvider);
    if (child == null) return;
    ref
        .read(ttsServiceProvider)
        .speak('sleep.good_night'.tr(args: [child.firstName]), child.language);
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final routines = ref.watch(routinesProvider).value ?? const <Routine>[];
    final stories = ref.watch(storiesProvider).value ?? const <Story>[];
    final pictograms = ref.watch(allPictogramsProvider);
    final language = context.locale.languageCode;
    final routine = eveningRoutine(routines);
    Pictogram? lastStep;
    if (routine != null) {
      final id = routine.steps.last.pictogramId;
      lastStep = pictograms.where((p) => p.id == id).firstOrNull;
    }
    final story = bedtimeStory(stories, DateTime.now());
    final textTheme = Theme.of(context).textTheme;
    const white = Colors.white;

    Widget card({required Widget child, VoidCallback? onTap}) => Material(
      color: _nightCard,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );

    return Scaffold(
      backgroundColor: _night,
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.35,
              child: CustomPaint(painter: BubblesPainter(_stars, count: 10)),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .backButtonTooltip,
                          color: white,
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: () => context.go(AppRoutes.home),
                        ),
                        const Spacer(),
                        const MyCardButton(),
                      ],
                    ),
                    const Icon(Icons.nightlight_round, size: 64, color: _moon),
                    const SizedBox(height: 12),
                    if (child != null)
                      Center(
                        child: ChildAvatar(
                          firstName: child.firstName,
                          photo: child.photo,
                          avatar: child.avatar,
                          radius: 56,
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'sleep.good_night'.tr(args: [child?.firstName ?? '']),
                      textAlign: TextAlign.center,
                      style: textTheme.headlineMedium?.copyWith(color: white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'sleep.subtitle'.tr(),
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium?.copyWith(
                        color: white.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // La dernière étape de la routine du soir.
                    card(
                      onTap: () => context.go(AppRoutes.schedule),
                      child: Row(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: lastStep == null
                                ? const Icon(
                                    Icons.bed_rounded,
                                    size: 48,
                                    color: _night,
                                  )
                                : PictogramImage(lastStep.image),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'sleep.last_step'.tr(),
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: white.withValues(alpha: 0.75),
                                  ),
                                ),
                                Text(
                                  lastStep == null
                                      ? 'sleep.no_routine'.tr()
                                      : (language == 'ar'
                                            ? lastStep.labelAr
                                            : lastStep.labelFr),
                                  style: textTheme.titleLarge?.copyWith(
                                    color: white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: white),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // L'histoire du soir.
                    if (story != null)
                      card(
                        onTap: () => context.go(AppRoutes.readStory(story.id)),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 84,
                              height: 84,
                              child: Icon(
                                Icons.auto_stories_rounded,
                                size: 52,
                                color: _moon,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'sleep.story'.tr(),
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: white.withValues(alpha: 0.75),
                                    ),
                                  ),
                                  Text(
                                    story.titre(language),
                                    style: textTheme.titleLarge?.copyWith(
                                      color: white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: white),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                    Text(
                      'sleep.games_sleeping'.tr(),
                      textAlign: TextAlign.center,
                      style: textTheme.bodyLarge?.copyWith(
                        color: white.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _moon,
                          foregroundColor: _night,
                          minimumSize: const Size(200, 56),
                        ),
                        onPressed: () => context.go(AppRoutes.communication),
                        icon: const Icon(Icons.record_voice_over_rounded),
                        label: Text('common.communicate'.tr()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
