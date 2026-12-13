import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../guide/game_guide.dart';

export '../guide/game_guide.dart' show GuideDemo, globalRectOf;

/// Barre du haut d'une partie : bouton pause, rail où avance une locomotive
/// et, si [onListen] est donné, bouton haut-parleur pour réécouter la
/// consigne.
class GameTopBar extends StatelessWidget {
  const GameTopBar({
    super.key,
    required this.progress,
    required this.onPause,
    this.onListen,
  });

  /// Avancement de la partie, entre 0 et 1.
  final double progress;
  final VoidCallback onPause;
  final VoidCallback? onListen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          TrainRoundButton(
            tooltip: 'games.pause'.tr(),
            icon: Icons.pause_rounded,
            onPressed: onPause,
          ),
          const SizedBox(width: 12),
          Expanded(child: RailProgress(progress: progress)),
          const SizedBox(width: 12),
          if (onListen != null)
            TrainRoundButton(
              tooltip: 'games.listen_again'.tr(),
              icon: Icons.volume_up_rounded,
              filled: true,
              onPressed: onListen,
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// Une partie au style « Compter » : le ciel, la barre du haut, la mascotte
/// qui dit la consigne, puis le jeu ([child]).
class GameStage extends StatelessWidget {
  const GameStage({
    super.key,
    required this.progress,
    required this.onPause,
    required this.onListen,
    required this.instruction,
    required this.language,
    required this.child,
    this.hint,
    this.guide,
    this.guideFirstDelay = const Duration(milliseconds: 900),
  });

  /// Attente avant la première démonstration de la mascotte.
  final Duration guideFirstDelay;

  final double progress;
  final VoidCallback onPause;
  final VoidCallback onListen;
  final String instruction;

  /// Ce que la main de la mascotte montre (voir [GameGuide]) ; `null` :
  /// pas de démonstration.
  final GuideDemo? Function()? guide;

  /// Un petit message sous la consigne (« Essaie encore une fois ! »).
  final String? hint;

  /// Langue de la consigne (celle de l'enfant).
  final String language;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final direction = language == 'ar' ? TextDirection.rtl : TextDirection.ltr;
    // Écran bas (téléphone en paysage) : la place va au jeu.
    final short = MediaQuery.sizeOf(context).height < TrainPage.shortHeight;

    return Scaffold(
      backgroundColor: trainBackground(context),
      body: Column(
        children: [
          Stack(
            children: [
              const Positioned.fill(child: ClipRect(child: TrainSky())),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    GameTopBar(
                      progress: progress,
                      onPause: onPause,
                      onListen: onListen,
                    ),
                    if (short)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                        child: Text(
                          hint == null ? instruction : '$instruction\n$hint',
                          textAlign: TextAlign.center,
                          textDirection: direction,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.brightness == Brightness.dark
                                ? Colors.white
                                : TrainColors.violetDeep,
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            GuideMascot(size: 64, onTap: onListen),
                            const SizedBox(width: 10),
                            Flexible(
                              child: SpeechBubble(
                                title: instruction,
                                subtitle: hint,
                                textDirection: direction,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SafeArea(
              top: false,
              child: switch (guide) {
                final demo? => GameGuide(
                  demo: demo,
                  firstDelay: guideFirstDelay,
                  child: child,
                ),
                null => child,
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Fenêtre de pause : « Reprendre » ou « Quitter ». Renvoie `true` si
/// l'enfant veut quitter. Toucher à côté reprend la partie.
Future<bool> showPauseDialog(BuildContext context) async {
  final settings = ProviderScope.containerOf(context).read(settingsProvider);
  final quit = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black38,
    transitionDuration: settings.duration(const Duration(milliseconds: 250)),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => AlertDialog(
      backgroundColor: trainBackground(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text(
        'games.pause_title'.tr(),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : TrainColors.violetDeep,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TrainButton(
            label: 'games.resume'.tr(),
            icon: Icons.play_arrow_rounded,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          const SizedBox(height: 16),
          TrainButton(
            label: 'games.quit'.tr(),
            icon: Icons.close_rounded,
            filled: false,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    ),
  );
  return quit ?? false;
}

/// Écran de fin de partie : étoiles gagnées (1 à 3), boutons « Rejouer »
/// et « Retour ». Pas de son, apparition douce des étoiles.
class GameEndView extends ConsumerWidget {
  const GameEndView({
    super.key,
    required this.result,
    required this.onReplay,
    required this.onBack,
    this.celebration,
  });

  final GameResult result;

  /// Une scène sous le score (jeux de compter : le train arrive en gare).
  final Widget? celebration;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final textTheme = Theme.of(context).textTheme;
    final titleColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : TrainColors.violetDeep;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Écran bas : la place va au score et aux boutons.
            if (celebration == null &&
                MediaQuery.sizeOf(context).height >= TrainPage.shortHeight) ...[
              const GuideMascot(size: 110, hop: true),
              const SizedBox(height: 16),
            ],
            Semantics(
              label: 'games.stars_won'.tr(
                namedArgs: {'count': '${result.stars}'},
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: settings.duration(
                        Duration(milliseconds: 500 + 250 * i),
                      ),
                      curve: Curves.easeOutBack,
                      builder: (context, value, child) =>
                          Transform.scale(scale: value, child: child),
                      child: Icon(
                        Icons.star_rounded,
                        size: 88,
                        color: i < result.stars
                            ? TrainColors.star
                            : TrainColors.violetLight.withValues(alpha: 0.4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'games.end_title'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.headlineLarge?.copyWith(
                color: titleColor,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'games.score_of'.tr(
                namedArgs: {
                  'score': '${result.score}',
                  'total': '${result.total}',
                },
              ),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(color: titleColor),
            ),
            if (result.levelUnlocked) ...[
              const SizedBox(height: 12),
              Text(
                'games.level_unlocked'.tr(),
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  color: Colors.green.shade700,
                ),
              ),
            ],
            if (celebration case final scene?) ...[
              const SizedBox(height: 16),
              SizedBox(width: 360, child: scene),
            ],
            const SizedBox(height: 32),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                TrainButton(
                  label: 'games.replay'.tr(),
                  icon: Icons.replay_rounded,
                  onPressed: onReplay,
                ),
                TrainButton(
                  label: 'games.back'.tr(),
                  icon: Icons.home_rounded,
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

/// Filtre qui met un choix déjà essayé en gris.
const ColorFilter greyscaleFilter = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);
