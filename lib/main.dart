import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/language_sync.dart';
import 'core/localization/module_asset_loader.dart';
import 'core/monitoring.dart';
import 'core/reminder_service.dart';
import 'core/reminder_sync.dart';
import 'core/routine_widget.dart';
import 'data/local/local_cache.dart';
import 'features/settings/settings_provider.dart';
import 'firebase_options.dart';
import 'features/album/badge_host.dart';
import 'features/calm/calm_button.dart';
import 'features/calm/alert_host.dart';
import 'features/home/access_control.dart';
import 'features/messages/message_host.dart';
import 'features/mood/mood_checkin_host.dart';
import 'features/profile/child_theme.dart';
import 'features/lock/child_lock_host.dart';
import 'features/rest/bedtime.dart';
import 'features/rest/screensaver.dart';
import 'features/splash/startup_splash.dart';
import 'app/transitions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await EasyLocalization.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Crashlytics (erreurs) et Analytics (événements), sur téléphone.
  await Monitoring.init();

  // Rappels de routine (notifications locales).
  await ReminderService.instance.init();

  // Ouvre le cache local (Hive) de l'espace enfant avant le premier écran ;
  // celui de l'espace parent juste après le premier affichage.
  await LocalCache.init();

  // Réglages sensoriels, chargés une fois avant le premier écran.
  final prefs = await SharedPreferences.getInstance();

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('fr'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('fr'),
      startLocale: const Locale('fr'),
      saveLocale: true,
      useOnlyLangCode: true,
      assetLoader: const ModuleAssetLoader(),
      child: ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const AutismApp(),
      ),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(LocalCache.openRemainingBoxes()),
  );
}

class AutismApp extends ConsumerWidget {
  const AutismApp({super.key});

  /// Plafond de la taille du texte (téléphone × choix du parent) : au-delà,
  /// même les écrans prévus pour 150 % débordent.
  static const double _maxTextScale = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Clair ou sombre : choix du parent, ou l'heure en automatique.
    final sombre = ref.watch(themeModeProvider) == ThemeMode.dark;
    final contraste = ref.watch(
      settingsProvider.select((s) => s.contrasteEleve),
    );
    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    final policeFacile = ref.watch(
      settingsProvider.select((s) => s.policeFacile),
    );
    final tailleTexte = ref.watch(
      settingsProvider.select((s) => s.tailleTexte.facteur),
    );
    final accent = ref.watch(childThemeProvider);

    return MaterialApp.router(
      title: 'Sawti',
      debugShowCheckedModeBanner: false,
      theme:
          AppTheme.forSettings(
            sombre: sombre,
            contraste: contraste,
            accent: accent,
            policeFacile: policeFacile,
          ).copyWith(
            pageTransitionsTheme: AppTransitions.theme(animations: animations),
          ),
      // Passage clair ↔ sombre en fondu doux (AnimatedTheme, utilisé par
      // MaterialApp). Animations coupées : changement instantané.
      themeAnimationDuration: animations
          ? const Duration(milliseconds: 600)
          : Duration.zero,
      locale: context.locale,
      supportedLocales: context.supportedLocales,
      localizationsDelegates: context.localizationDelegates,
      // Espace enfant dans la langue de l'enfant actif, espace parent
      // dans celle du parent (voir LanguageSync).
      builder: (context, child) {
        // Taille du texte : celle du téléphone multipliée par celle choisie
        // par le parent (100, 125 ou 150 %).
        final media = MediaQuery.of(context);
        final scale = (media.textScaler.scale(1) * tailleTexte).clamp(
          1.0,
          _maxTextScale,
        );
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(scale)),
          // Écran de démarrage animé (logo qui fait coucou), par-dessus le
          // premier écran qui se charge derrière.
          child: StartupSplash(
            child: ReminderSyncHost(
              // Widget Android « Ma journée » (rien sur le web).
              child: RoutineWidgetHost(
                router: ref.read(routerProvider),
                child: LanguageSync(
                  router: ref.read(routerProvider),
                  child: MoodCheckInHost(
                    router: ref.read(routerProvider),
                    child: ChildLockHost(
                      router: ref.read(routerProvider),
                      child: AlertHost(
                        router: ref.read(routerProvider),
                        // Messages en images du parent, par-dessus l'écran.
                        child: MessageHost(
                          router: ref.read(routerProvider),
                          // Badges tout juste gagnés (« Mon album »).
                          child: BadgeHost(
                            router: ref.read(routerProvider),
                            // Contrôle parental : temps passé, « Encore 2
                            // minutes », puis « C'est fini pour aujourd'hui ».
                            child: AccessHost(
                              router: ref.read(routerProvider),
                              child: CalmButtonOverlay(
                                router: ref.read(routerProvider),
                                // Écran de veille après 2 minutes sans
                                // toucher, et « Bonne nuit » à l'heure du
                                // coucher.
                                child: BedtimeHost(
                                  router: ref.read(routerProvider),
                                  child: ScreensaverHost(
                                    router: ref.read(routerProvider),
                                    child: child ?? const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      routerConfig: ref.read(routerProvider),
    );
  }
}
