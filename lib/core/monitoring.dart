import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Suivi des erreurs (Firebase Crashlytics) et des événements (Firebase
/// Analytics).
/// - Crashlytics : seulement sur téléphone et tablette (Android, iOS), il
///   ne marche pas dans le navigateur.
/// - Analytics : sur téléphone, tablette et web.
/// Rien n'est envoyé en mode debug, ni pendant les tests.
class Monitoring {
  Monitoring._();

  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Crashlytics prêt (téléphone seulement).
  static bool _ready = false;

  /// Analytics prêt (téléphone et web).
  static bool _analyticsReady = false;

  /// À appeler dans `main.dart`, après `Firebase.initializeApp`.
  static Future<void> init() async {
    if (_mobile) {
      try {
        final crashlytics = FirebaseCrashlytics.instance;
        // Pas d'envoi pendant le développement.
        await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
        FlutterError.onError = crashlytics.recordFlutterFatalError;
        PlatformDispatcher.instance.onError = (error, stack) {
          crashlytics.recordError(error, stack, fatal: true);
          return true;
        };
        _ready = true;
      } catch (error) {
        debugPrint('Crashlytics indisponible : $error');
      }
    }
    if (_mobile || kIsWeb) {
      try {
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(
          !kDebugMode,
        );
        _analyticsReady = true;
      } catch (error) {
        debugPrint('Analytics indisponible : $error');
      }
    }
  }

  /// `true` si les erreurs partent vraiment vers Crashlytics : sur
  /// téléphone, en mode release (`flutter run --release`).
  static bool get isActive => _ready && !kDebugMode;

  /// Lance une erreur de test, non attrapée, pour vérifier que Crashlytics
  /// la reçoit (étape 3 de la configuration Firebase). L'app continue.
  static void throwTestException() {
    Future<void>.microtask(
      () => throw StateError('Sawti : erreur de test Crashlytics'),
    );
  }

  /// Signale une erreur non bloquante (elle n'arrête pas l'app).
  static void reportError(Object error, StackTrace? stack, {String? reason}) {
    debugPrint('${reason ?? 'Erreur'} : $error');
    if (!_ready) return;
    FirebaseCrashlytics.instance.recordError(error, stack, reason: reason);
  }

  /// Une routine terminée par l'enfant.
  static Future<void> routineTerminee({
    required String name,
    required int stars,
  }) => _log('routine_terminee', {'nom': name, 'etoiles': stars});

  /// Une partie de jeu terminée.
  static Future<void> jeuTermine({
    required String name,
    required int score,
    required int stars,
  }) => _log('jeu_termine', {'nom': name, 'score': score, 'etoiles': stars});

  /// Une phrase de « Parler » lue en entier ([words] pictogrammes).
  static Future<void> phraseLue({required int words}) =>
      _log('phrase_lue', {'mots': words});

  /// Une histoire sociale lue jusqu'à la dernière page.
  static Future<void> histoireLue({required String name}) =>
      _log('histoire_lue', {'nom': name});

  /// Un pictogramme ajouté par le parent ([source] : `photo`, `arasaac`...).
  static Future<void> pictoAjoute({required String source}) =>
      _log('picto_ajoute', {'source': source});

  static Future<void> _log(String name, Map<String, Object> parameters) async {
    if (!_analyticsReady || kDebugMode) return;
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: parameters,
      );
    } catch (error) {
      debugPrint('Événement $name non envoyé : $error');
    }
  }
}
