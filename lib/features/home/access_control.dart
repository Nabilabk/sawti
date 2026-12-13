import 'dart:async';
import 'dart:convert';
import 'dart:math' show max, min;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/time_of_day.dart';
import '../../core/tts_service.dart';
import '../../data/models/home_layout.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../parent/space/parent_space_widgets.dart'
    show routineForNow, routineStepsDoneProvider;
import '../settings/settings_provider.dart';
import 'home_cards.dart';

// ---------------------------------------------------------------------------
// Où est l'enfant ?
// ---------------------------------------------------------------------------

/// L'espace (carte de l'accueil) qui correspond au chemin [path], ou
/// `null` (accueil, coin calme…). Le chemin le plus long gagne :
/// `/schedule/week` est « Ma semaine », pas « Ma journée ».
HomeCard? cardForPath(String path) {
  HomeCard? best;
  var bestLength = 0;
  for (final card in HomeCard.values) {
    final route = homeCardInfo(card).route;
    final inside = path == route || path.startsWith('$route/');
    if (inside && route.length > bestLength) {
      best = card;
      bestLength = route.length;
    }
  }
  return best;
}

/// Chemins qui ne comptent pas dans le temps d'écran de l'enfant et ne
/// sont jamais bloqués : espace parent, choix de l'enfant, accueil guidé,
/// « À propos », coin calme et humeur (toujours accessibles, même quand
/// le temps est fini), « Ma carte » (fiche d'urgence, toujours lisible),
/// et l'écran de fin lui-même.
const List<String> _freePrefixes = [
  '/parent',
  '/ma-carte',
  '/bonne-nuit',
  '/who',
  '/onboarding',
  '/about',
  '/calm',
  '/mood',
  '/fini',
];

/// Vrai si [path] est dans l'espace enfant et compte dans son temps.
bool countsAsChildTime(String path) => !_freePrefixes.any(path.startsWith);

// ---------------------------------------------------------------------------
// Temps passé aujourd'hui (sur cet appareil)
// ---------------------------------------------------------------------------

/// Le temps passé aujourd'hui par l'enfant actif, en secondes : par
/// espace (clé = nom de la carte) et au total (clé `total`).
class UsageToday {
  const UsageToday({
    this.childId = '',
    this.date = '',
    this.seconds = const {},
  });

  final String childId;

  /// `aaaa-mm-jj`.
  final String date;
  final Map<String, int> seconds;

  int of(HomeCard card) => seconds[card.name] ?? 0;

  int get total => seconds['total'] ?? 0;
}

String _today() {
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}

String _usageKey(String childId, String date) => 'usage_${childId}_$date';

/// Garde le temps passé aujourd'hui (SharedPreferences : il survit à la
/// fermeture de l'app) et repart à zéro chaque jour.
class UsageNotifier extends Notifier<UsageToday> {
  @override
  UsageToday build() {
    final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
    if (childId == null) return const UsageToday();
    final date = _today();
    final raw = ref
        .read(sharedPreferencesProvider)
        .getString(_usageKey(childId, date));
    final seconds = <String, int>{};
    if (raw != null) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in map.entries) {
          final value = entry.value;
          if (value is num) seconds[entry.key] = value.toInt();
        }
      } catch (_) {
        // Données abîmées : on repart de zéro pour aujourd'hui.
      }
    }
    return UsageToday(childId: childId, date: date, seconds: seconds);
  }

  /// Ajoute [secs] secondes au total, et à l'espace [card] s'il y en a un.
  void add(HomeCard? card, int secs) {
    final current = state;
    if (current.childId.isEmpty) return;
    final today = _today();
    // Nouveau jour : le compteur repart de zéro.
    final base = today == current.date ? current.seconds : <String, int>{};
    final next = {
      ...base,
      'total': (base['total'] ?? 0) + secs,
      if (card != null) card.name: (base[card.name] ?? 0) + secs,
    };
    state = UsageToday(childId: current.childId, date: today, seconds: next);
    ref
        .read(sharedPreferencesProvider)
        .setString(_usageKey(current.childId, today), jsonEncode(next));
  }
}

final usageProvider = NotifierProvider<UsageNotifier, UsageToday>(
  UsageNotifier.new,
);

// ---------------------------------------------------------------------------
// Un espace est-il ouvert ?
// ---------------------------------------------------------------------------

/// Pourquoi un espace est fermé.
enum AccessBlock {
  /// Ouvert.
  none,

  /// En dehors de sa plage horaire.
  hours,

  /// Son temps limite du jour est atteint.
  cardLimit,

  /// Le temps limite de toute l'app est atteint.
  appLimit,

  /// La routine en cours n'est pas terminée.
  routine,
}

/// État d'un espace : [block], et l'heure d'ouverture (minutes depuis
/// minuit) quand il est fermé à cause de sa plage horaire.
typedef CardAccess = ({AccessBlock block, int? opensAt});

const CardAccess _open = (block: AccessBlock.none, opensAt: null);

/// La routine du moment est terminée (ou il n'y en a pas) : les espaces
/// « débloqués après la routine » s'ouvrent.
final currentRoutineDoneProvider = Provider<bool>((ref) {
  final routines = ref.watch(routinesProvider).value ?? const <Routine>[];
  final now = DateTime.now();
  final Routine? routine = routineForNow(routines, now);
  if (routine == null || routine.steps.isEmpty) return true;
  final done = max(
    ref.watch(routineStepsDoneProvider(routine.id)).value ?? 0,
    routine.stepsDoneOn(now),
  );
  return done >= routine.steps.length;
});

/// Vrai quand le temps limite de toute l'app est atteint aujourd'hui.
final appTimeUpProvider = Provider<bool>((ref) {
  final layout =
      ref.watch(selectedChildProvider)?.homeLayout ?? const HomeLayout();
  final limit = layout.appLimit;
  if (limit == null) return false;
  return ref.watch(usageProvider).total >= limit * 60;
});

/// L'heure, mise à jour toutes les 15 secondes : les cartes se grisent
/// (ou se rouvrent) toutes seules quand une plage horaire commence ou
/// finit, sans recharger la page.
final clockProvider = StreamProvider<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 15), (_) => DateTime.now()),
);

/// L'état de l'espace [card] pour l'enfant actif, maintenant.
final cardAccessProvider = Provider.family<CardAccess, HomeCard>((ref, card) {
  ref.watch(clockProvider);
  if (ref.watch(appTimeUpProvider)) {
    return (block: AccessBlock.appLimit, opensAt: null);
  }
  final layout =
      ref.watch(selectedChildProvider)?.homeLayout ?? const HomeLayout();
  final rule = layout.ruleOf(card);
  if (rule.isEmpty) return _open;

  final now = DateTime.now();
  if (rule.hasHours && !isBetween(now, rule.from!, rule.to!)) {
    return (block: AccessBlock.hours, opensAt: rule.from);
  }
  final limit = rule.dailyLimit;
  if (limit != null && ref.watch(usageProvider).of(card) >= limit * 60) {
    return (block: AccessBlock.cardLimit, opensAt: null);
  }
  if (rule.afterRoutine && !ref.watch(currentRoutineDoneProvider)) {
    return (block: AccessBlock.routine, opensAt: null);
  }
  return _open;
});

/// Secondes qui restent avant que l'enfant doive s'arrêter, dans l'espace
/// [card] (ou sur l'accueil si `null`) : le plus petit entre le temps
/// limite de l'app, celui de l'espace et la fin de sa plage horaire.
/// `null` : aucune limite.
int? remainingSeconds(HomeLayout layout, UsageToday usage, HomeCard? card) {
  int? best;
  void keep(int value) => best = best == null ? value : min(best!, value);

  final appLimit = layout.appLimit;
  if (appLimit != null) keep(appLimit * 60 - usage.total);

  if (card != null) {
    final rule = layout.ruleOf(card);
    final limit = rule.dailyLimit;
    if (limit != null) keep(limit * 60 - usage.of(card));
    if (rule.hasHours) {
      final now = DateTime.now();
      if (!isBetween(now, rule.from!, rule.to!)) {
        // La plage est finie (ou pas commencée) : plus de temps.
        keep(0);
      } else {
        final nowSeconds = now.hour * 3600 + now.minute * 60 + now.second;
        var untilEnd = rule.to! * 60 - nowSeconds;
        // Plage qui passe minuit (22:00 → 07:00) : la fin est demain.
        if (untilEnd < 0) untilEnd += 24 * 3600;
        keep(untilEnd);
      }
    }
  }
  return best;
}

/// Petit texte d'une carte fermée (sous son nom, sur l'accueil).
String blockedCaption(CardAccess access) => switch (access.block) {
  AccessBlock.hours => formatMinutes(access.opensAt ?? 0),
  AccessBlock.cardLimit || AccessBlock.appLimit => 'space.access.tomorrow'.tr(),
  AccessBlock.routine => 'space.access.after_routine_short'.tr(),
  AccessBlock.none => '',
};

/// Icône d'une carte fermée.
IconData blockedIcon(AccessBlock block) => switch (block) {
  AccessBlock.hours => Icons.schedule_rounded,
  AccessBlock.cardLimit ||
  AccessBlock.appLimit => Icons.hourglass_bottom_rounded,
  AccessBlock.routine => Icons.checklist_rounded,
  AccessBlock.none => Icons.check_rounded,
};

/// La phrase dite (et affichée) quand l'enfant touche une carte fermée.
String blockedMessage(String label, CardAccess access) =>
    switch (access.block) {
      AccessBlock.hours => 'space.access.opens_at'.tr(
        args: [label, formatMinutes(access.opensAt ?? 0)],
      ),
      AccessBlock.cardLimit ||
      AccessBlock.appLimit => 'space.access.done_today'.tr(args: [label]),
      AccessBlock.routine => 'space.access.routine_first'.tr(args: [label]),
      AccessBlock.none => '',
    };

// ---------------------------------------------------------------------------
// Le gardien : compte le temps, prévient 2 minutes avant, arrête en douceur
// ---------------------------------------------------------------------------

/// Posé par-dessus toute l'app (main.dart). Toutes les 5 secondes passées
/// dans l'espace enfant : ajoute ce temps (total et espace), l'envoie à
/// Firestore chaque minute (statistiques), affiche « Encore 2 minutes »
/// avec un petit minuteur doux, puis ouvre « C'est fini pour aujourd'hui »
/// quand le temps est écoulé (sans coupure brutale).
class AccessHost extends ConsumerStatefulWidget {
  const AccessHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<AccessHost> createState() => _AccessHostState();
}

class _AccessHostState extends ConsumerState<AccessHost> {
  /// On compte seconde par seconde : le minuteur affiche le temps exact.
  static const int _step = 1;
  static const int _warnAt = 120;

  Timer? _timer;

  /// L'app est au premier plan (onglet visible et actif, téléphone
  /// allumé). Sinon on ne compte pas : seul le temps réellement passé
  /// devant l'app est compté.
  bool _foreground = true;
  late final AppLifecycleListener _lifecycle;

  /// Secondes restantes affichées dans le bandeau (`null` : pas de bandeau).
  int? _warning;

  /// Compte à rebours déjà annoncé à voix haute (espace, ou `app`) : la
  /// voix ne le dit qu'une fois, même si l'enfant change d'écran.
  String? _announced;
  int _sinceSync = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: _step), (_) => _tick());
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) =>
          _foreground = state == AppLifecycleState.resumed,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final path = widget.router.state.uri.path;
    // Onglet caché, autre fenêtre active, téléphone en veille : on ne
    // compte pas ce temps.
    if (!_foreground) return;
    if (!countsAsChildTime(path)) {
      if (_warning != null) setState(() => _warning = null);
      return;
    }
    final card = cardForPath(path);
    ref.read(usageProvider.notifier).add(card, _step);

    _sinceSync += _step;
    if (_sinceSync >= 60) {
      _sinceSync = 0;
      _syncToFirestore();
    }

    final layout =
        ref.read(selectedChildProvider)?.homeLayout ?? const HomeLayout();
    final remaining = remainingSeconds(layout, ref.read(usageProvider), card);

    if (remaining == null || remaining > _warnAt) {
      _announced = null;
      if (_warning != null) setState(() => _warning = null);
      return;
    }
    if (remaining <= 0) {
      setState(() => _warning = null);
      widget.router.go(AppRoutes.timeUp);
      return;
    }
    setState(() => _warning = remaining);
    // Annonce une seule fois, avec le temps exact qui reste (« Encore
    // 1 minute et 27 secondes »).
    final key = card?.name ?? 'app';
    if (_announced != key) {
      _announced = key;
      final language = ref.read(selectedChildProvider)?.language ?? 'fr';
      ref.read(ttsServiceProvider).speak(spokenTimeLeft(remaining), language);
    }
  }

  /// Temps du jour dans Firestore (`children/{id}/usage/{date}`), pour les
  /// statistiques du parent et du thérapeute. Marche aussi hors ligne.
  void _syncToFirestore() {
    final usage = ref.read(usageProvider);
    final repository = ref.read(childRepositoryProvider);
    if (repository == null || usage.childId.isEmpty) return;
    repository.saveUsage(usage.childId, usage.date, usage.seconds).catchError((
      Object error,
    ) {
      debugPrint('Temps passé non envoyé : $error');
    });
  }

  @override
  Widget build(BuildContext context) {
    final warning = _warning;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (warning != null)
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            child: SafeArea(
              child: Center(child: _TwoMinutesBanner(secondsLeft: warning)),
            ),
          ),
      ],
    );
  }
}

/// Le temps qui reste, dit à voix haute : « Encore 1 minute et 27
/// secondes ».
String spokenTimeLeft(int seconds) {
  final m = seconds ~/ 60;
  final sec = seconds % 60;
  final parts = [
    if (m == 1) 'space.access.voice_minute_one'.tr(),
    if (m > 1) 'space.access.voice_minutes'.tr(args: ['$m']),
    if (sec == 1) 'space.access.voice_second_one'.tr(),
    if (sec > 1) 'space.access.voice_seconds'.tr(args: ['$sec']),
  ];
  return 'space.access.time_left'.tr(
    args: [parts.join(' ${'space.access.voice_and'.tr()} ')],
  );
}

/// Temps avant la fermeture d'un espace, écrit sous sa carte : « 1:47 »
/// (moins d'une heure) ou « 1 h 05 ».
String formatRemaining(int seconds) {
  final s = max(0, seconds);
  if (s >= 3600) {
    return 'space.access.hours_minutes'.tr(
      args: ['${s ~/ 3600}', ((s % 3600) ~/ 60).toString().padLeft(2, '0')],
    );
  }
  return _mmss(s);
}

/// « 1:47 » : minutes et secondes.
String _mmss(int seconds) {
  final s = seconds.clamp(0, 99 * 60);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Bandeau doux « Encore 1:47 » avec un petit disque qui se vide.
class _TwoMinutesBanner extends StatelessWidget {
  const _TwoMinutesBanner({required this.secondsLeft});

  final int secondsLeft;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Pas de liveRegion : TalkBack répéterait le temps chaque seconde.
    // La voix l'annonce déjà une fois.
    return Semantics(
      label: spokenTimeLeft(secondsLeft),
      excludeSemantics: true,
      child: Material(
        color: scheme.primaryContainer,
        elevation: 3,
        borderRadius: BorderRadius.circular(32),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 32,
                child: CircularProgressIndicator(
                  value: (secondsLeft / 120).clamp(0.0, 1.0),
                  strokeWidth: 6,
                  color: scheme.primary,
                  backgroundColor: scheme.surface,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                // « Encore 1:47 » : les secondes exactes qui restent.
                'space.access.time_left'.tr(args: [_mmss(secondsLeft)]),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
