import 'package:shared_preferences/shared_preferences.dart';
import 'features/settings/settings_provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/localization/module_asset_loader.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await EasyLocalization.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  final prefs = await SharedPreferences.getInstance();

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('fr'),
        Locale('ar'),
      ],
      path: 'assets/translations',
      fallbackLocale: const Locale('fr'),
      startLocale: const Locale('fr'),
      saveLocale: true,
      useOnlyLangCode: true,
      assetLoader: const ModuleAssetLoader(),
      child: ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const AutismApp(),
      ),
    ),
  );
}

class AutismApp extends ConsumerWidget {
  const AutismApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sombre = ref.watch(settingsProvider.select((s) => s.modeSombre));
    final contraste =
        ref.watch(settingsProvider.select((s) => s.contrasteEleve));
    final animations =
        ref.watch(settingsProvider.select((s) => s.animationsActives));

    return MaterialApp.router(
      title: 'AutiConnect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forSettings(sombre: sombre, contraste: contraste),
      // Animations coupées : le changement de thème est instantané.
      themeAnimationDuration:
          animations ? kThemeAnimationDuration : Duration.zero,
      locale: context.locale,
      supportedLocales: context.supportedLocales,
      localizationsDelegates: context.localizationDelegates,
      routerConfig: ref.read(routerProvider),
    );
  }
}