import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';
import 'auth_service.dart';
import 'child_form_dialog.dart';

/// Accueil du parent connecté : la liste de ses enfants et le bouton
/// « Ajouter un enfant ». Toucher un enfant le rend actif.
class ParentHomeScreen extends ConsumerWidget {
  const ParentHomeScreen({super.key});

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addChild(BuildContext context, WidgetRef ref) async {
    final result = await showChildFormDialog(context);
    final repository = ref.read(childRepositoryProvider);
    if (result == null || repository == null) return;
    try {
      final childId = await repository.addChild(
        firstName: result.firstName,
        age: result.age,
        language: result.language,
      );
      ref.read(selectedChildIdProvider.notifier).select(childId);
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, 'Impossible d\'ajouter l\'enfant. Réessayez.');
      }
    }
  }

  Future<void> _editChild(
    BuildContext context,
    WidgetRef ref,
    Child child,
  ) async {
    final result = await showChildFormDialog(context, child: child);
    final repository = ref.read(childRepositoryProvider);
    if (result == null || repository == null) return;
    try {
      await repository.updateChild(Child(
        id: child.id,
        firstName: result.firstName,
        age: result.age,
        language: result.language,
      ));
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, 'Impossible de modifier le profil. Réessayez.');
      }
    }
  }

  Future<void> _deleteChild(
    BuildContext context,
    WidgetRef ref,
    Child child,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Supprimer ${child.firstName} ?'),
        content: const Text(
          'Son profil et ses pictogrammes seront supprimés définitivement.',
        ),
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
    final repository = ref.read(childRepositoryProvider);
    if (confirmed != true || repository == null) return;
    try {
      await repository.deleteChild(child.id);
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, 'Impossible de supprimer l\'enfant. Réessayez.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parent = ref.watch(currentParentProvider).value;
    final children = ref.watch(childrenProvider);
    final selectedChild = ref.watch(selectedChildProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Espace parent'),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authServiceProvider).signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addChild(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter un enfant'),
      ),
      body: SafeArea(
        child: ListView(
          // Laisse la place au bouton « Ajouter un enfant ».
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 96),
          children: [
            Text(
              parent == null ? 'Bonjour' : 'Bonjour ${parent.name}',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 24),
            ...children.when(
              loading: () => const [
                Center(child: CircularProgressIndicator()),
              ],
              error: (_, _) => const [
                Text(
                  'Impossible de charger les enfants.',
                  textAlign: TextAlign.center,
                ),
              ],
              data: (list) => list.isEmpty
                  ? const [
                      Text(
                        'Aucun enfant pour l\'instant.\n'
                        'Appuyez sur « Ajouter un enfant ».',
                        textAlign: TextAlign.center,
                      ),
                    ]
                  : [
                      for (final child in list)
                        _ChildCard(
                          child: child,
                          selected: child.id == selectedChild?.id,
                          onTap: () => ref
                              .read(selectedChildIdProvider.notifier)
                              .select(child.id),
                          onEdit: () => _editChild(context, ref, child),
                          onDelete: () => _deleteChild(context, ref, child),
                        ),
                    ],
            ),
            if (selectedChild != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: () => context.go(AppRoutes.pictograms),
                icon: const Icon(Icons.grid_view),
                label: Text('Pictogrammes de ${selectedChild.firstName}'),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => context.go(AppRoutes.routines),
                icon: const Icon(Icons.schedule),
                label: Text('Routines de ${selectedChild.firstName}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    required this.child,
    required this.selected,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Child child;

  /// `true` si c'est l'enfant actif.
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final language = child.language == 'ar' ? 'arabe' : 'français';

    return Card(
      color: selected ? colorScheme.primaryContainer : null,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(
          selected ? Icons.check_circle : Icons.child_care,
          color: colorScheme.primary,
          size: 36,
        ),
        title: Text(child.firstName),
        subtitle: Text('${child.age} ans · $language'),
        selected: selected,
        onTap: onTap,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Modifier',
              icon: const Icon(Icons.edit_outlined),
              onPressed: onEdit,
            ),
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
