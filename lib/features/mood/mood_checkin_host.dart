import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/models/mood.dart';
import '../../data/repositories/child_repository.dart';
import '../settings/settings_provider.dart';
import 'mood_checkin_screen.dart';

/// Ouvre « Comment je me sens ? » sur l'accueil enfant, une fois par jour
/// et par enfant (si le parent ne l'a pas désactivé).
class MoodCheckInHost extends ConsumerStatefulWidget {
  const MoodCheckInHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<MoodCheckInHost> createState() => _MoodCheckInHostState();
}

class _MoodCheckInHostState extends ConsumerState<MoodCheckInHost> {
  /// « enfant|jour » déjà proposé pendant cette session.
  String? _askedFor;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_check);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (!mounted) return;
    final child = ref.read(selectedChildProvider);
    if (child == null || !ref.read(settingsProvider).checkinHumeur) return;

    final path = widget.router.state.uri.path;
    if (path != AppRoutes.home) return;

    if (!MoodCheckIn.isDue(ref.read(sharedPreferencesProvider), child.id)) {
      return;
    }
    final token = '${child.id}|${Mood.dateKey(DateTime.now())}';
    if (_askedFor == token) return;
    _askedFor = token;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.router.push(AppRoutes.mood);
    });
  }

  @override
  Widget build(BuildContext context) {
    // L'enfant actif peut arriver après le premier écran (chargement).
    ref.listen(selectedChildProvider, (_, _) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    return widget.child;
  }
}