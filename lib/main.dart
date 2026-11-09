
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/localization/module_asset_loader.dart';
import 'core/monitoring.dart';
import 'data/local/local_cache.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await EasyLocalization.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Crashlytics (erreurs) et Analytics (événements), sur téléphone.
  await Monitoring.init();

  // Ouvre le cache local (Hive) avant le premier écran.
  await LocalCache.init();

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
      child: const ProviderScope(
        child: AutismApp(),
      ),
    ),
  );
}

class AutismApp extends StatelessWidget {
  const AutismApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'AutiConnect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: context.locale,
      supportedLocales: context.supportedLocales,
      localizationsDelegates: context.localizationDelegates,
      routerConfig: ProviderScope.containerOf(context)
          .read(routerProvider),
    );
  }
}
