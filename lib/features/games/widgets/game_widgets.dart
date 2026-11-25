import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/big_button.dart';
import '../../settings/settings_provider.dart';
import '../../counting/train_widgets.dart';
import '../game_finish.dart';

/// Barre du haut d'une partie : bouton pause discret, barre de progression
/// douce et, si [onListen] est donné, bouton haut-parleur pour réécouter la
/// consigne.
class GameTopBar extends ConsumerWidget {
  const GameTopBar({
    super.key,
    required this.progress,
    required this.onPause,
    this.onListen,
    this.train = false,
  });

  /// Avancement de la partie, entre 0 et 1.
  final double progress;
  final VoidCallback onPause;
  final VoidCallback? onListen;

  /// Jeux de compter : la barre est un rail où avance une locomotive.
  final bool train;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final color = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'games.pause'.tr(),
            icon: const Icon(Icons.pause_rounded),
            color: color.withValues(alpha: 0.7),
            onPressed: onPause,
          ),
          const SizedBox(width: 8),
          if (train)
            Expanded(child: RailProgress(progress: progress))
          else
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress.clamp(0, 1)),
                duration: settings.duration(const Duration(milliseconds: 500)),
                curve: Curves.easeOut,
                builder: (context, value, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: 12,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.18),
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
          if (onListen != null)
            IconButton(
              tooltip: 'games.listen_again'.tr(),
              iconSize: 36,
              icon: const Icon(Icons.volume_up_rounded),
              color: color,
              onPressed: onListen,
            )
          else
            const SizedBox(width: 48),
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
      title: Text('games.pause_title'.tr(), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigButton(
            label: 'games.resume'.tr(),
            icon: Icons.play_arrow_rounded,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.close_rounded),
            label: Text('games.quit'.tr()),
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

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                            ? Colors.amber
                            : AppTheme.text.withValues(alpha: 0.15),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'games.end_title'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.headlineLarge,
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
              style: textTheme.titleMedium,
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
                BigButton(
                  label: 'games.replay'.tr(),
                  icon: Icons.replay_rounded,
                  onPressed: onReplay,
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      BigButton.minSize,
                      BigButton.minSize,
                    ),
                  ),
                  onPressed: onBack,
                  icon: const Icon(Icons.home_rounded),
                  label: Text('games.back'.tr()),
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
