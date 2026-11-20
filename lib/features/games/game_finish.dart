import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/progress.dart';
import '../../data/models/sticker.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../rewards/rewards_service.dart';
import '../rewards/sticker_dialog.dart';
import 'game_progress_store.dart';
import 'game_rules.dart';
import 'game_type.dart';

/// Le résultat d'une partie terminée.
class GameResult {
  const GameResult({
    required this.score,
    required this.stars,
    required this.levelUnlocked,
    this.newStickers = const [],
  });

  /// Bonnes réponses du premier coup, sur 10.
  final int score;

  /// Étoiles gagnées (1 à 3).
  final int stars;

  /// Un nouveau niveau vient d'être débloqué.
  final bool levelUnlocked;

  /// Autocollants débloqués grâce à cette partie.
  final List<Sticker> newStickers;
}

/// Enregistre la fin d'une activité (partie ou routine) dans les progrès
/// de l'enfant actif et renvoie les autocollants qu'elle débloque.
/// Sans parent connecté, rien n'est envoyé (liste vide).
Future<List<Sticker>> recordActivity(
  WidgetRef ref, {
  required String type,
  required String name,
  required int stars,
  int score = 0,
  Duration duration = Duration.zero,
  int level = 0,
  List<String> found = const [],
  List<String> missed = const [],
}) async {
  final repository = ref.read(progressRepositoryProvider);
  final child = ref.read(selectedChildProvider);
  if (repository == null || child == null) return const [];

  final before = ref.read(totalStarsProvider);
  try {
    final progress = await repository.record(
      childId: child.id,
      type: type,
      name: name,
      stars: stars,
      score: score,
      duration: duration,
      level: level,
      found: found,
      missed: missed,
    );
    return ref
        .read(rewardsServiceProvider)
        .newlyUnlocked(before: before, after: before + progress.stars);
  } catch (error) {
    debugPrint('Progrès non enregistré : $error');
    return const [];
  }
}

/// Fin de partie : calcule les étoiles, débloque le niveau suivant
/// (8/10), enregistre la partie avec `progressRepository.record(...)`.
Future<GameResult> finishGame(
  WidgetRef ref, {
  required GameType game,
  required int level,
  required int score,
  required Duration duration,
  List<String> found = const [],
  List<String> missed = const [],
}) async {
  final stars = GameRules.starsForScore(score);
  final levelUnlocked = await ref
      .read(gameProgressStoreProvider)
      .saveResult(
        ref.read(playingChildIdProvider),
        game,
        playedLevel: level,
        score: score,
      );
  // Le menu des jeux reste ouvert sous la partie et ne se redessine pas
  // tout seul : on recrée le store pour qu'il affiche le nouveau niveau.
  if (levelUnlocked) ref.invalidate(gameProgressStoreProvider);
  final stickers = await recordActivity(
    ref,
    type: progressTypeGame,
    name: game.id,
    stars: stars,
    score: score,
    duration: duration,
    level: level,
    found: found,
    missed: missed,
  );
  return GameResult(
    score: score,
    stars: stars,
    levelUnlocked: levelUnlocked,
    newStickers: stickers,
  );
}

/// Montre, l'un après l'autre, les messages doux des nouveaux autocollants.
Future<void> showNewStickers(
  BuildContext context,
  List<Sticker> stickers,
) async {
  for (final sticker in stickers) {
    if (!context.mounted) return;
    await showNewStickerDialog(context, sticker);
  }
}
