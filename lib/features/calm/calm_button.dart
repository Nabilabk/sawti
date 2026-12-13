import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/scanning.dart';
import '../settings/settings_provider.dart';

/// Petit bouton nuage, posé par-dessus toute l'app : il ouvre le coin calme
/// depuis n'importe quel écran enfant. Caché dans l'espace parent, l'accueil
/// guidé, « À propos » et le coin calme lui-même.
class CalmButtonOverlay extends ConsumerWidget {
  const CalmButtonOverlay({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  /// Chemins où le nuage n'apparaît pas.
  static const List<String> _hiddenPrefixes = [
    '/parent',
    '/calm',
    '/mood',
    '/onboarding',
    '/about',
    '/who',
  ];

  static bool _isChildSpace(String path) =>
      !_hiddenPrefixes.any(path.startsWith);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        // Se met à jour à chaque changement d'écran.
        ListenableBuilder(
          listenable: router.routerDelegate,
          builder: (context, _) {
            final path = router.state.uri.path;
            final visible = _isChildSpace(path);

            return PositionedDirectional(
              end: 16,
              bottom: 16,
              child: SafeArea(
                child: IgnorePointer(
                  ignoring: !visible,
                  child: AnimatedOpacity(
                    opacity: visible ? 1 : 0,
                    // Apparition douce, instantanée si animations coupées.
                    duration: animations
                        ? const Duration(milliseconds: 400)
                        : Duration.zero,
                    // Le balayage l'allume aussi, après les cartes de
                    // l'écran (un appui n'importe où l'ouvre alors).
                    child: ScanTarget(
                      global: true,
                      radius: 999,
                      onSelect: visible
                          ? () => router.push(AppRoutes.calm)
                          : null,
                      child: Semantics(
                        button: true,
                        label: 'calm.title'.tr(),
                        child: Material(
                          color: Colors.white,
                          shape: const CircleBorder(),
                          elevation: 3,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => router.push(AppRoutes.calm),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Icon(
                                Icons.cloud_rounded,
                                size: 40,
                                color: Theme.of(context).colorScheme.primary,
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
        ),
      ],
    );
  }
}
