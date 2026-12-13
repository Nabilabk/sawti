import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/time_of_day.dart';
import 'package:autism_app/features/rest/bedtime.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// « Bonne nuit » : l'heure fixée par le parent est déjà passée quand
/// l'enfant entre dans son espace → l'écran s'affiche une fois.
void main() {
  test('Heure du coucher déjà passée : nuit, pas encore montrée', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final now = minutesOf(DateTime.now());
    final settings = container.read(settingsProvider.notifier)
      ..setBonneNuit(true)
      ..setClairDe((now + 60) % (24 * 60));

    // Heure du coucher dans une heure : pas encore la nuit.
    settings.setHeureCoucher((now + 30) % (24 * 60));
    expect(container.read(bedtimeProvider), isFalse);

    // Le parent met une heure déjà passée.
    settings.setHeureCoucher((now - 30) % (24 * 60));
    expect(container.read(bedtimeProvider), isTrue);
    expect(container.read(bedtimeSeenProvider), isFalse);

    // L'écran « Bonne nuit » a été montré : « Retour » mène à l'accueil.
    container.read(bedtimeSeenProvider.notifier).markSeen();
    expect(container.read(bedtimeSeenProvider), isTrue);

    // Mode coupé : plus la nuit, et plus « déjà montré ».
    settings.setBonneNuit(false);
    expect(container.read(bedtimeProvider), isFalse);
    expect(container.read(bedtimeSeenProvider), isFalse);
  });
}
