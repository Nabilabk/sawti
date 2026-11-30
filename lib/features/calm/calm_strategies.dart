import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_provider.dart';

/// Ce qui peut aider l'enfant selon son niveau sur le thermomètre, avec
/// son pictogramme.
enum CalmStrategy {
  breathe('respirer', 'assets/pictograms/respirer.webp'),
  listen('ecouter', 'assets/pictograms/ecouter.webp'),
  hug('calin', 'assets/pictograms/calin.webp'),
  pause('pause', 'assets/pictograms/pause.webp'),
  drink('boire', 'assets/pictograms/boire.webp'),
  play('jouer', 'assets/pictograms/jouer.webp');

  const CalmStrategy(this.id, this.picto);

  final String id;
  final String picto;

  /// Les stratégies que le parent peut choisir pour les niveaux 4 et 5
  /// (« Jouer » n'y est pas : un enfant très fâché se calme d'abord).
  static const parentChoices = [breathe, listen, hug, pause, drink];

  String get label => 'calm.strategy_$id'.tr();

  /// Phrase dite à l'enfant pour les stratégies sans écran (câlin…).
  String get say => 'calm.say_$id'.tr();

  /// Respirer, écouter un son et jouer ouvrent un écran de l'app.
  bool get opensScreen =>
      this == CalmStrategy.breathe ||
      this == CalmStrategy.listen ||
      this == CalmStrategy.play;

  /// Cette aide a besoin d'un adulte : le parent est prévenu (alerte).
  bool get needsAdult => this == CalmStrategy.hug || this == CalmStrategy.drink;
}

/// Les stratégies choisies par le parent pour les niveaux 4 et 5 (toutes
/// par défaut), gardées sur l'appareil.
class CalmStrategiesNotifier extends Notifier<Set<CalmStrategy>> {
  static const _key = 'thermometer_strategies';

  @override
  Set<CalmStrategy> build() {
    final saved = ref.watch(sharedPreferencesProvider).getStringList(_key);
    if (saved == null) return CalmStrategy.parentChoices.toSet();
    return {
      for (final s in CalmStrategy.parentChoices)
        if (saved.contains(s.id)) s,
    };
  }

  Future<void> toggle(CalmStrategy strategy, bool on) async {
    final next = {...state};
    on ? next.add(strategy) : next.remove(strategy);
    state = next;
    await ref.read(sharedPreferencesProvider).setStringList(_key, [
      for (final s in CalmStrategy.parentChoices)
        if (next.contains(s)) s.id,
    ]);
  }
}

final calmStrategiesProvider =
    NotifierProvider<CalmStrategiesNotifier, Set<CalmStrategy>>(
      CalmStrategiesNotifier.new,
    );
