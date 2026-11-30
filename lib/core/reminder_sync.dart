import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/child_repository.dart';
import '../data/repositories/event_repository.dart';
import '../data/repositories/therapist_repository.dart';
import 'reminder_service.dart';

/// Replanifie les rappels dès que les routines changent (création,
/// modification, suppression, ici ou sur un autre téléphone du parent).
final reminderSyncProvider = Provider<void>((ref) {
  final children = ref.watch(childrenProvider).value;
  if (children == null) return;
  final service = ReminderService.instance;
  unawaited(service.keepOnlyChildren({for (final c in children) c.id}));
  for (final child in children) {
    unawaited(service.scheduleWeeklySummary(child));
    final routines = ref
        .watch(
          childRoutinesProvider((parentId: child.parentId, childId: child.id)),
        )
        .value;
    if (routines != null) unawaited(service.syncChild(child, routines));
    final events = ref
        .watch(
          childEventsProvider((parentId: child.parentId, childId: child.id)),
        )
        .value;
    if (events != null) unawaited(service.syncEvents(child, events));
  }
});

/// Garde [reminderSyncProvider] actif tant que l'app est ouverte.
class ReminderSyncHost extends ConsumerWidget {
  const ReminderSyncHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(reminderSyncProvider);
    return child;
  }
}
