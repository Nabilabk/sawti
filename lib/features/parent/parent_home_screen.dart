import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';
import 'auth_service.dart';
import 'child_form_dialog.dart';
import 'delete_account_dialog.dart';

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
        photo: result.photo,
      );
      ref.read(selectedChildIdProvider.notifier).select(childId);
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, 'parent.addChildError'.tr());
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
      await repository.updateProfile(
        child.copyWith(
          firstName: result.firstName,
          age: result.age,
          language: result.language,
          photo: result.photo,
        ),
      );
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, 'parent.editChildError'.tr());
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
        title: Text('parent.deleteChildTitle'.tr(args: [child.firstName])),
        content: Text('parent.deleteChildConfirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('common.delete'.tr()),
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
        _showMessage(context, 'parent.deleteChildError'.tr());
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
        title: Text('parent.title'.tr()),
        actions: [
          IconButton(
            tooltip: 'parent.logout'.tr(),
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authServiceProvider).signOut(),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'deleteAccount') showDeleteAccountDialog(context);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'deleteAccount',
                child: Text('parent.deleteAccount'.tr()),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addChild(context, ref),
        icon: const Icon(Icons.add),
        label: Text('parent.addChild'.tr()),
      ),
      body: SafeArea(
        child: ListView(
          // Laisse la place au bouton « Ajouter un enfant ».
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 96),
          children: [
            Text(
              parent == null
                  ? 'parent.greeting'.tr()
                  : 'parent.greetingWithName'.tr(args: [parent.name]),
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 24),
            ...children.when(
              loading: () => const [Center(child: CircularProgressIndicator())],
              error: (_, _) => [
                Text(
                  'parent.loadChildrenError'.tr(),
                  textAlign: TextAlign.center,
                ),
              ],
              data: (list) => list.isEmpty
                  ? [
                      Text(
                        'parent.noChildren'.tr(),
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
                label: Text(
                  'parent.childPictograms'.tr(args: [selectedChild.firstName]),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => context.go(AppRoutes.routines),
                icon: const Icon(Icons.schedule),
                label: Text(
                  'parent.childRoutines'.tr(args: [selectedChild.firstName]),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => context.go(AppRoutes.progress),
                icon: const Icon(Icons.insights),
                label: Text(
                  'parent.childProgress'.tr(args: [selectedChild.firstName]),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => context.go(AppRoutes.therapists),
                icon: const Icon(Icons.medical_services_outlined),
                label: Text(
                  'parent.childTherapists'.tr(args: [selectedChild.firstName]),
                ),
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
    final language = child.language == 'ar'
        ? 'common.arabic'.tr()
        : 'common.french'.tr();

    return Card(
      color: selected ? colorScheme.primaryContainer : null,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            ChildAvatar(firstName: child.firstName, photo: child.photo),
            if (selected)
              PositionedDirectional(
                end: -4,
                bottom: -4,
                child: Icon(
                  Icons.check_circle,
                  color: colorScheme.primary,
                  size: 20,
                ),
              ),
          ],
        ),
        title: Text(child.firstName),
        subtitle: Text(
          'parent.childAgeLanguage'.tr(args: [child.age.toString(), language]),
        ),
        selected: selected,
        onTap: onTap,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'common.edit'.tr(),
              icon: const Icon(Icons.edit_outlined),
              onPressed: onEdit,
            ),
            IconButton(
              tooltip: 'common.delete'.tr(),
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
