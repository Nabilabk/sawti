import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/sticker.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/seed/stickers.dart';

/// Calcule les autocollants débloqués à partir du total d'étoiles :
/// un autocollant toutes les 5 étoiles (voir `starsRequired`).
class RewardsService {
  const RewardsService();

  /// Les autocollants débloqués avec [totalStars] étoiles.
  List<Sticker> unlocked(int totalStars) => [
        for (final sticker in stickers)
          if (totalStars >= sticker.starsRequired) sticker,
      ];

  /// Le prochain autocollant à gagner, ou `null` si tous sont débloqués.
  Sticker? next(int totalStars) {
    for (final sticker in stickers) {
      if (totalStars < sticker.starsRequired) return sticker;
    }
    return null;
  }

  /// Étoiles qui manquent pour le prochain autocollant (0 si aucun).
  int starsToNext(int totalStars) {
    final target = next(totalStars);
    return target == null ? 0 : target.starsRequired - totalStars;
  }

  /// Les autocollants gagnés entre [before] et [after] étoiles : sert au
  /// message doux de fin de jeu ou de routine.
  List<Sticker> newlyUnlocked({required int before, required int after}) => [
        for (final sticker in stickers)
          if (before < sticker.starsRequired && after >= sticker.starsRequired)
            sticker,
      ];
}

final rewardsServiceProvider = Provider<RewardsService>(
  (ref) => const RewardsService(),
);

/// Les autocollants débloqués par l'enfant actif.
final unlockedStickersProvider = Provider<List<Sticker>>((ref) {
  final total = ref.watch(totalStarsProvider);
  return ref.watch(rewardsServiceProvider).unlocked(total);
});