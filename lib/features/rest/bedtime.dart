import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/time_of_day.dart';
import '../settings/settings_provider.dart';

/// Chemin de l'écran « Bonne nuit ».
const String goodNightPath = '/bonne-nuit';

/// Les espaces de jeu qui se ferment à l'heure du coucher. « Parler », la
/// routine, les histoires et le coin calme restent toujours ouverts.
const List<String> bedtimeClosedPrefixes = [
  '/games',
  '/counting',
  '/letters',
  '/drawing',
];

/// Vrai si [path] est un jeu fermé pendant la nuit.
bool closedAtBedtime(String path) =>
    bedtimeClosedPrefixes.any((p) => path == p || path.startsWith('$p/'));

/// Vrai pendant la nuit : de l'heure du coucher choisie par le parent
/// jusqu'au matin (heure du passage au thème clair), si le mode « Bonne
/// nuit » est activé. Vérifié chaque minute et au retour dans l'app.
class BedtimeNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(
      settingsProvider.select((s) => (s.bonneNuit, s.heureCoucher, s.clairDe)),
    );
    final timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
    final lifecycle = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(() {
      timer.cancel();
      lifecycle.dispose();
    });
    return _compute();
  }

  bool _compute() {
    final s = ref.read(settingsProvider);
    if (!s.bonneNuit) return false;
    return isBetween(DateTime.now(), s.heureCoucher, s.clairDe);
  }

  void _refresh() {
    final next = _compute();
    if (next != state) state = next;
  }
}

final bedtimeProvider = NotifierProvider<BedtimeNotifier, bool>(
  BedtimeNotifier.new,
);

/// Vrai quand l'écran « Bonne nuit » a déjà été montré cette nuit : en
/// entrant dans l'espace enfant après l'heure du coucher, il s'affiche
/// une fois ; ensuite, « Retour » mène à l'accueil (pour « Parler »...).
/// Revient à faux le matin.
class BedtimeSeenNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(bedtimeProvider);
    return false;
  }

  void markSeen() {
    if (!state) state = true;
  }
}

final bedtimeSeenProvider = NotifierProvider<BedtimeSeenNotifier, bool>(
  BedtimeSeenNotifier.new,
);

/// Quand l'heure du coucher arrive, l'enfant qui joue est emmené
/// doucement vers « Bonne nuit » (les jeux se ferment). S'il est déjà
/// dans « Parler », une histoire ou le coin calme, on ne l'interrompt
/// pas : seul l'accueil et les jeux mènent à « Bonne nuit ».
class BedtimeHost extends ConsumerWidget {
  const BedtimeHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(bedtimeProvider, (previous, night) {
      if (!night || previous == true) return;
      final path = router.currentPath;
      if (path == '/' || closedAtBedtime(path)) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => router.go(goodNightPath),
        );
      }
    });
    return child;
  }
}
