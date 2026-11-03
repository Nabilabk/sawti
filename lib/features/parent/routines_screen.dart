import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/routine_repository.dart';

/// Les routines de l'enfant actif, vues par le parent. Toucher une
/// routine l'ouvre pour la modifier.
class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  Future<void> _deleteRoutine(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Supprimer « ${routine.name} » ?'),
        content: const Text('La routine sera supprimée définitivement.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    final repository = ref.read(routineRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (confirmed != true || repository == null || child == null) return;
    try {
      await repository.deleteRoutine(child.id, routine.id);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Impossible de supprimer la routine. Réessayez.'),
        ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final routines = ref.watch(routinesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          child == null ? 'Routines' : 'Routines de ${child.firstName}',
        ),
      ),
      floatingActionButton: child == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.go(AppRoutes.editRoutine),
              icon: const Icon(Icons.add),
              label: const Text('Créer une routine'),
            ),
      body: SafeArea(
        child: routines.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const Center(
            child: Text('Impossible de charger les routines.'),
          ),
          data: (list) => list.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Aucune routine pour l\'instant.\n'
                      'Appuyez sur « Créer une routine ».',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  // Laisse la place au bouton « Créer une routine ».
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    for (final routine in list)
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          title: Text(routine.name),
                          subtitle: Text(
                            '${routineMoments[routine.moment] ?? routine.moment}'
                            ' · ${routine.steps.length} étapes'
                            ' · ${routine.totalMinutes} min',
                          ),
                          onTap: () => context.go(
                            AppRoutes.editRoutine,
                            extra: routine,
                          ),
                          trailing: IconButton(
                            tooltip: 'Supprimer',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _deleteRoutine(context, ref, routine),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
