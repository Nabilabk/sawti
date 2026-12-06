import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:home_widget/home_widget.dart';

import '../app/router.dart';
import '../data/models/pictogram.dart';
import '../data/models/routine.dart';
import '../data/models/sensory_settings.dart';
import '../data/repositories/child_repository.dart';
import '../data/repositories/pictogram_repository.dart';
import '../data/repositories/routine_repository.dart';
import '../features/parent/space/parent_space_widgets.dart'
    show routineForNow, routineStepsDoneProvider;
import '../features/settings/settings_provider.dart';
import 'pictogram_image.dart';

/// Widget Android « Ma journée » sur l'écran d'accueil du téléphone : la
/// prochaine étape de la routine de l'enfant actif (pictogramme, mot et
/// « Étape 2 sur 5 »). Un appui ouvre « Ma journée ».
///
/// L'app range toutes les routines de l'enfant dans le stockage du widget ;
/// le widget (RoutineWidgetProvider.kt) choisit lui-même la routine du
/// moment (même règle que [routineForNow]) et ses couleurs (claires ou
/// sombres selon l'heure, comme le thème de l'app). Il reste donc juste
/// même app fermée : à midi, à 18 h ou le lendemain.
///
/// Rien sur le web ni hors d'Android.
class RoutineWidget {
  RoutineWidget._();

  /// Nom complet du widget côté Android.
  static const String androidProvider =
      'com.autismapp.autism_app.RoutineWidgetProvider';

  /// Clé des données dans le stockage du widget (JSON).
  static const String dataKey = 'sawti_routine_widget';

  /// Adresse donnée par un appui sur le widget (son chemin : « Ma journée »).
  static const String launchPath = AppRoutes.schedule;

  /// Vrai seulement sur un téléphone Android.
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Dernières données envoyées : rien n'est renvoyé si rien n'a changé.
  static String? _lastSent;

  /// Une mise à jour à la fois, la plus récente gagne.
  static Future<void> _queue = Future<void>.value();
  static _Snapshot? _waiting;

  /// Images déjà rangées pour le widget : image du pictogramme → fichier.
  static final Map<String, String> _imageFiles = {};

  static void _schedule(_Snapshot snapshot) {
    final first = _waiting == null;
    _waiting = snapshot;
    if (!first) return;
    _queue = _queue.then((_) async {
      final next = _waiting;
      _waiting = null;
      if (next == null) return;
      try {
        await _push(next);
      } catch (error) {
        debugPrint('Widget Ma journée non mis à jour : $error');
      }
    });
  }

  static Future<void> _push(_Snapshot s) async {
    final texts = await _texts(s.language);
    final now = DateTime.now();
    final routines = <Map<String, Object?>>[];
    for (final routine in s.routines) {
      final steps = <Map<String, String>>[];
      for (final step in routine.steps) {
        final picto = s.pictograms[step.pictogramId];
        steps.add({
          'label': picto == null
              ? ''
              : (s.language == 'ar' ? picto.labelAr : picto.labelFr),
          'image': picto == null ? '' : await _imageFile(picto.image),
        });
      }
      routines.add({
        'id': routine.id,
        'name': routine.name,
        'moment': routine.moment,
        'date': routineDay(now),
        'done': s.done[routine.id] ?? 0,
        'steps': steps,
      });
    }
    final data = jsonEncode({
      'child': s.childName,
      'lang': s.language,
      'pictosSeuls': s.pictosSeuls,
      'theme': s.theme.name,
      'clairDe': s.clairDe,
      'sombreDe': s.sombreDe,
      // La routine du moment, d'après l'app (le widget refait ce choix).
      'now': routineForNow(s.routines, now)?.id ?? '',
      'texts': texts,
      'routines': routines,
    });
    if (data == _lastSent) return;
    await HomeWidget.saveWidgetData<String>(dataKey, data);
    await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
    _lastSent = data;
    await _scheduleRefreshes(s, now);
  }

  /// Les textes du widget dans la langue de l'enfant (même si l'app est
  /// dans celle du parent) : module `my_day`.
  static Future<Map<String, String>> _texts(String language) async {
    final lang = language == 'ar' ? 'ar' : 'fr';
    final json = jsonDecode(
      await rootBundle.loadString('assets/translations/$lang/my_day.json'),
    ) as Map<String, dynamic>;
    String get(String key) => json[key] as String? ?? '';
    return {
      'now': get('widget_now'),
      'step': get('widget_step'),
      'done': get('widget_done'),
      'empty': get('widget_empty'),
      'open': get('widget_open'),
    };
  }

  /// Range l'image d'un pictogramme (petite, 256 px) dans un fichier que
  /// le widget peut lire. Vide si elle n'est pas disponible (hors ligne).
  static Future<String> _imageFile(String image) async {
    if (image.isEmpty) return '';
    final known = _imageFiles[image];
    if (known != null) return known;
    final ImageProvider? provider = image.startsWith('assets/')
        ? AssetImage(assetImagePath(image))
        : image.startsWith('http')
        ? CachedNetworkImageProvider(image)
        : image.startsWith('data:')
        ? MemoryImage(base64Decode(image.substring(image.indexOf(',') + 1)))
        : null;
    if (provider == null) return '';
    final key =
        'picto_${sha1.convert(utf8.encode(image)).toString().substring(0, 16)}';
    try {
      final path = await HomeWidget.saveImage(
        key,
        ResizeImage(provider, width: 256, policy: ResizeImagePolicy.fit),
      );
      _imageFiles[image] = path;
      return path;
    } catch (error) {
      debugPrint('Image du widget indisponible : $error');
      return '';
    }
  }

  /// Le widget se redessine tout seul aux changements d'heure qui comptent,
  /// pour les prochaines 24 h : routine du moment (midi, 18 h), nouveau
  /// jour (minuit), passage clair ↔ sombre.
  static Future<void> _scheduleRefreshes(_Snapshot s, DateTime now) async {
    final today = DateTime(now.year, now.month, now.day);
    final minutes = <int>{12 * 60, 18 * 60, 0, s.clairDe, s.sombreDe};
    final times = <DateTime>[
      for (final m in minutes)
        for (final day in [today, today.add(const Duration(days: 1))])
          day.add(Duration(minutes: m)),
    ].where((t) => t.isAfter(now)).toList()..sort();
    await HomeWidget.scheduleWidgetUpdates(
      times.where((t) => t.difference(now).inHours < 24).toList(),
      qualifiedAndroidName: androidProvider,
    );
  }

  /// Appui sur le widget : ouvre « Ma journée ».
  static void openFrom(Uri? uri, GoRouter router) {
    if (uri == null) return;
    router.go(launchPath);
  }
}

/// Ce que le widget montre, lu dans les providers.
class _Snapshot {
  const _Snapshot({
    required this.childName,
    required this.language,
    required this.routines,
    required this.pictograms,
    required this.done,
    required this.pictosSeuls,
    required this.theme,
    required this.clairDe,
    required this.sombreDe,
  });

  final String childName;
  final String language;
  final List<Routine> routines;
  final Map<String, Pictogram> pictograms;

  /// Étapes faites aujourd'hui, par routine.
  final Map<String, int> done;
  final bool pictosSeuls;
  final ModeTheme theme;
  final int clairDe;
  final int sombreDe;
}

/// Met le widget à jour quand l'enfant actif, ses routines (changement de
/// routine, étape validée) ou les réglages d'affichage changent.
final routineWidgetSyncProvider = Provider<void>((ref) {
  if (!RoutineWidget.supported) return;
  final child = ref.watch(selectedChildProvider);
  final routines = ref.watch(routinesProvider).value;
  final pictograms = ref.watch(pictogramsProvider).value;
  final display = ref.watch(
    settingsProvider.select(
      (s) => (s.pictosSeuls, s.modeTheme, s.clairDe, s.sombreDe),
    ),
  );
  // Encore en chargement : le widget garde ce qu'il montre.
  if (child != null && (routines == null || pictograms == null)) return;
  final list = child == null ? const <Routine>[] : routines!;
  final now = DateTime.now();
  RoutineWidget._schedule(
    _Snapshot(
      childName: child?.firstName ?? '',
      language: child?.language ?? 'fr',
      routines: list,
      pictograms: {for (final p in pictograms ?? const <Pictogram>[]) p.id: p},
      // Le meilleur entre l'appareil et la routine enregistrée en ligne,
      // comme le contrôle parental.
      done: {
        for (final r in list)
          r.id: [
            ref.watch(routineStepsDoneProvider(r.id)).value ?? 0,
            r.stepsDoneOn(now),
          ].reduce((a, b) => a > b ? a : b).clamp(0, r.steps.length),
      },
      pictosSeuls: display.$1,
      theme: display.$2,
      clairDe: display.$3,
      sombreDe: display.$4,
    ),
  );
});

/// Garde le widget à jour tant que l'app est ouverte, et ouvre « Ma
/// journée » quand l'enfant touche le widget (app fermée ou ouverte).
class RoutineWidgetHost extends ConsumerStatefulWidget {
  const RoutineWidgetHost({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<RoutineWidgetHost> createState() => _RoutineWidgetHostState();
}

class _RoutineWidgetHostState extends ConsumerState<RoutineWidgetHost> {
  StreamSubscription<Uri?>? _clicks;

  @override
  void initState() {
    super.initState();
    if (!RoutineWidget.supported) return;
    unawaited(
      HomeWidget.initiallyLaunchedFromHomeWidget().then(
        (uri) => RoutineWidget.openFrom(uri, widget.router),
        onError: (_) {},
      ),
    );
    _clicks = HomeWidget.widgetClicked.listen(
      (uri) => RoutineWidget.openFrom(uri, widget.router),
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _clicks?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(routineWidgetSyncProvider);
    return widget.child;
  }
}
