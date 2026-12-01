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
    this.total = GameRules.questionsPerGame,
  });

  /// Bonnes réponses du premier coup, sur [total].
  final int score;

  /// Nombre de questions de la partie (10, ou 5 pour « Remplis le panier »).
  final int total;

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
///
/// Une partie de [total] questions autre que 10 est enregistrée avec un
/// score ramené sur 10, comme les autres jeux (statistiques, rapport).
/// Pour un jeu de compter (ou de lettres), [found] et [missed] sont les
/// nombres (ou les lettres) demandés : ils mettent à jour ceux maîtrisés et
/// à retravailler.
Future<GameResult> finishGame(
  WidgetRef ref, {
  required GameType game,
  required int level,
  required int score,
  required Duration duration,
  int total = GameRules.questionsPerGame,
  List<String> found = const [],
  List<String> missed = const [],
}) async {
  final stars = GameRules.starsForScore(score, total: total);
  final scoreOn10 = total == GameRules.questionsPerGame
      ? score
      : (score * GameRules.questionsPerGame / total).round();
  final levelUnlocked = await ref
      .read(gameProgressStoreProvider)
      .saveResult(
        ref.read(playingChildIdProvider),
        game,
        playedLevel: level,
        score: scoreOn10,
      );
  if (game.isCounting) await _saveCountingStreaks(ref, found, missed);
  if (game.isLetters) await _saveLetterStreaks(ref, found, missed);
  // Le menu des jeux reste ouvert sous la partie et ne se redessine pas
  // tout seul : on recrée le store pour qu'il affiche le nouveau niveau.
  if (levelUnlocked) ref.invalidate(gameProgressStoreProvider);
  final stickers = await recordActivity(
    ref,
    type: game.isCounting
        ? progressTypeCounting
        : game.isLetters
        ? progressTypeLetters
        : progressTypeGame,
    name: game.id,
    stars: stars,
    score: scoreOn10,
    duration: duration,
    level: level,
    found: found,
    missed: missed,
  );
  return GameResult(
    score: score,
    total: total,
    stars: stars,
    levelUnlocked: levelUnlocked,
    newStickers: stickers,
  );
}

/// Met à jour les réussites de suite de chaque nombre sur la fiche de
/// l'enfant (marche aussi sans Internet : envoyé plus tard).
Future<void> _saveCountingStreaks(
  WidgetRef ref,
  List<String> found,
  List<String> missed,
) async {
  final child = ref.read(selectedChildProvider);
  if (child == null) return;
  List<int> numbers(List<String> ids) => [
    for (final id in ids)
      if (int.tryParse(id) case final int number) number,
  ];
  try {
    await ref
        .read(childRepositoryProvider)
        ?.saveCountingStreaks(
          child.id,
          child.counting.streaksAfter(
            found: numbers(found),
            missed: numbers(missed),
          ),
        );
  } catch (error) {
    debugPrint('Séries de compter non enregistrées : $error');
  }
}

/// Met à jour les réussites de suite de chaque lettre sur la fiche de
/// l'enfant (marche aussi sans Internet).
Future<void> _saveLetterStreaks(
  WidgetRef ref,
  List<String> found,
  List<String> missed,
) async {
  final child = ref.read(selectedChildProvider);
  if (child == null) return;
  try {
    await ref
        .read(childRepositoryProvider)
        ?.saveLetterStreaks(
          child.id,
          child.letters.streaksAfter(found: found, missed: missed),
        );
  } catch (error) {
    debugPrint('Séries des lettres non enregistrées : $error');
  }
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
