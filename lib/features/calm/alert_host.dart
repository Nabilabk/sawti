import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/time_of_day.dart';
import '../../data/repositories/alert_repository.dart';
import '../../data/repositories/child_repository.dart';
import 'calm_strategies.dart';

/// Affiche au parent les besoins de l'enfant (par exemple « a besoin d'un
/// câlin ») dès qu'il est dans l'espace parent : tout de suite si l'alerte
/// arrive pendant qu'il y est, ou en y entrant plus tard.
class AlertHost extends ConsumerStatefulWidget {
  const AlertHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<AlertHost> createState() => _AlertHostState();
}

class _AlertHostState extends ConsumerState<AlertHost> {
  /// Alertes déjà montrées pendant cette session.
  final _shown = <String>{};
  bool _open = false;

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
    if (!mounted || _open) return;
    // Seulement dans l'espace parent (jamais devant l'enfant).
    if (!widget.router.state.uri.path.startsWith(AppRoutes.parent)) return;
    final alerts = ref.read(unseenAlertsProvider).value ?? const [];
    final fresh = [
      for (final alert in alerts)
        if (!_shown.contains(alert.id)) alert,
    ];
    if (fresh.isEmpty) return;
    final navigatorContext =
        widget.router.routerDelegate.navigatorKey.currentContext;
    if (navigatorContext == null) return;

    _shown.addAll(fresh.map((a) => a.id));
    _open = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await showDialog<void>(
        context: navigatorContext,
        barrierDismissible: false,
        builder: (_) => _AlertDialog(alerts: fresh),
      );
      _open = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(unseenAlertsProvider, (_, _) => _check());
    return widget.child;
  }
}

/// « Votre enfant a besoin de vous » : un pictogramme et l'heure par
/// besoin, et « J'y vais ».
class _AlertDialog extends ConsumerWidget {
  const _AlertDialog({required this.alerts});

  final List<ChildAlert> alerts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final name = child?.firstName ?? '';
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      icon: const Icon(Icons.favorite_rounded, size: 40),
      title: Text('calm.alert_title'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final alert in alerts) ...[
            Row(
              children: [
                if (CalmStrategy.values
                        .where((s) => s.id == alert.need)
                        .firstOrNull
                    case final strategy?)
                  SizedBox(
                    width: 56,
                    height: 56,
                    child: PictogramImage(strategy.picto),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'calm.alert_need_${alert.need}'.tr(args: [name]),
                        style: textTheme.titleMedium,
                      ),
                      Text(
                        'calm.alert_at'.tr(
                          args: [formatMinutes(minutesOf(alert.date))],
                        ),
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
      actions: [
        FilledButton.icon(
          icon: const Icon(Icons.directions_run),
          label: Text('calm.alert_ok'.tr()),
          onPressed: () {
            final repository = ref.read(alertRepositoryProvider);
            if (repository != null && child != null) {
              for (final alert in alerts) {
                repository.markSeen(child.id, alert.id);
              }
            }
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
