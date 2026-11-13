import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:autism_app/data/repositories/child_repository.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test("L'enfant choisi est retrouvé quand l'app est rouverte", () async {
    final first = ProviderContainer();
    await first.read(selectedChildIdProvider.notifier).select('lina');
    first.dispose();

    // Nouvelle « ouverture » de l'app : l'id est relu sur l'appareil.
    final second = ProviderContainer();
    addTearDown(second.dispose);
    second.read(selectedChildIdProvider);
    await pumpEventQueue();

    expect(second.read(selectedChildIdProvider), 'lina');
  });
}
