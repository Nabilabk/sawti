import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/sync/sync_service.dart';

/// L'espace parent (et thérapeute) : son thème, et le bandeau
/// « Hors ligne ».
class ParentSpace extends StatelessWidget {
  const ParentSpace({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ParentTheme.light,
      child: OfflineBanner(child: child),
    );
  }
}

/// Petit bandeau discret « Hors ligne » en bas de l'espace parent quand il
/// n'y a pas d'Internet. Il indique aussi combien de changements attendent
/// d'être envoyés. Pas de son, pas d'animation brusque.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(connectivityProvider).value ?? true;
    final pending = ref.watch(pendingWritesProvider).value ?? 0;
    if (online) return child;

    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: child,
          ),
        ),
        Material(
          color: colorScheme.surfaceContainerHighest,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pending == 0
                          ? 'common.offline'.tr()
                          : 'common.offlinePending'.tr(args: ['$pending']),
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
