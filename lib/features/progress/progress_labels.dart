import 'package:easy_localization/easy_localization.dart';

import '../../data/models/progress.dart';

/// Nom affiché d'un jeu : la traduction de `progress.games.<nom>` si elle
/// existe (`emotions`, `memoire`, `image_mot`, `tri`), sinon le nom brut.
String gameLabel(String name) {
  final key = 'progress.games.$name';
  final translated = key.tr();
  return translated == key ? name : translated;
}

/// Nom affiché d'une activité : le nom de la routine, celui du jeu, le
/// titre de l'histoire, ou « Objectif atteint » pour un bonus.
String activityLabel(Progress progress) {
  if (progress.isGame) return gameLabel(progress.name);
  if (progress.isDrawing) {
    if (progress.name.startsWith('coloriage')) {
      return 'drawing.activity_coloring'.tr();
    }
    return progress.name.startsWith('guide')
        ? 'drawing.activity_guided'.tr()
        : 'drawing.activity_free'.tr();
  }
  if (progress.isBonus) {
    final separator = progress.name.indexOf(':');
    final type = separator < 0 ? '' : progress.name.substring(0, separator);
    final target = separator < 0 ? '' : progress.name.substring(separator + 1);
    return 'goals.bonusActivity'.tr(args: [goalTargetLabel(type, target)]);
  }
  return progress.name;
}

/// Nom affiché de la cible d'un objectif : « N'importe quel jeu », le nom
/// du jeu traduit, le nom de la routine ou le titre de l'histoire.
String goalTargetLabel(String type, String target) {
  if (target.isEmpty) return 'goals.any.$type'.tr();
  return type == progressTypeGame ||
          type == progressTypeCounting ||
          type == progressTypeLetters
      ? gameLabel(target)
      : target;
}

/// Une durée en « 4 min 30 s ».
String durationLabel(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds % 60;
  if (seconds == 0) return 'progress.minutesOnly'.tr(args: ['$minutes']);
  return 'progress.minutesSeconds'.tr(args: ['$minutes', '$seconds']);
}
