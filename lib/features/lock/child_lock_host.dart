import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../settings/settings_provider.dart';

/// Mode verrouillé : plein écran immersif sur les écrans enfant (les barres
/// du téléphone sont cachées), barres normales dans l'espace parent.
/// Sans effet sur le web, où le plein écran n'existe pas.
class ChildLockHost extends ConsumerStatefulWidget {
  const ChildLockHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  /// Écrans qui ne sont pas côté enfant.
  static const List<String> _parentPrefixes = [
    '/parent',
    '/onboarding',
    '/about',
  ];

  static bool isChildSpace(String path) =>
      !_parentPrefixes.any(path.startsWith);

  @override
  ConsumerState<ChildLockHost> createState() => _ChildLockHostState();
}

class _ChildLockHostState extends ConsumerState<ChildLockHost> {
  /// Dernier mode appliqué, pour ne pas le redemander à chaque écran.
  bool? _immersive;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_apply);
    WidgetsBinding.instance.addPostFrameCallback((_) => _apply());
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_apply);
    super.dispose();
  }

  void _apply() {
    if (!mounted || kIsWeb) return;
    final locked = ref.read(settingsProvider).modeVerrouille;
    final path = widget.router.currentPath;
    final immersive = locked && ChildLockHost.isChildSpace(path);
    if (immersive == _immersive) return;
    _immersive = immersive;
    SystemChrome.setEnabledSystemUIMode(
      immersive ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Le parent active ou désactive le mode : appliqué tout de suite.
    ref.listen(
      settingsProvider.select((s) => s.modeVerrouille),
      (_, _) => _apply(),
    );
    return widget.child;
  }
}
