import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';

import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';
import 'auth_service.dart';
import 'child_form_dialog.dart';

/// Ajouter, modifier et supprimer un enfant : utilisé par le sélecteur
/// d'enfant, l'accueil et l'onglet Compte.

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Formulaire « Ajouter un enfant ». Le nouvel enfant devient l'enfant actif.
Future<void> addChild(BuildContext context, WidgetRef ref) async {
  final result = await showChildFormDialog(context);
  final repository = ref.read(childRepositoryProvider);
  if (result == null || repository == null) return;
  try {
    final childId = await repository.addChild(
      firstName: result.firstName,
      age: result.age,
      language: result.language,
      photo: result.photo,
      avatar: result.avatar,
      favoriteColor: result.favoriteColor,
    );
    await ref.read(selectedChildIdProvider.notifier).select(childId);
    // Le questionnaire de réglages est proposé, jamais imposé.
    if (context.mounted) {
      final router = GoRouter.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            content: Text('setup.child_added'.tr(args: [result.firstName])),
            action: SnackBarAction(
              label: 'setup.child_added_action'.tr(),
              onPressed: () =>
                  router.push(AppRoutes.smartSetup(childId: childId)),
            ),
          ),
        );
    }
  } catch (_) {
    if (context.mounted) _showMessage(context, 'parent.addChildError'.tr());
  }
}

/// Refaire le questionnaire de configuration intelligente de [child].
Future<void> redoSmartSetup(BuildContext context, Child child) async {
  await context.push(AppRoutes.smartSetup(childId: child.id));
}

/// Formulaire pré-rempli pour modifier le profil de [child].
Future<void> editChild(BuildContext context, WidgetRef ref, Child child) async {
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
        avatar: result.avatar,
        favoriteColor: result.favoriteColor,
      ),
    );
  } catch (_) {
    if (context.mounted) _showMessage(context, 'parent.editChildError'.tr());
  }
}

/// Supprime [child] après confirmation. Pour un co-parent, la fiche
/// appartient à l'autre parent : il la quitte seulement.
Future<void> deleteChild(
  BuildContext context,
  WidgetRef ref,
  Child child,
) async {
  final me = ref.read(authServiceProvider).currentUid;
  if (me != null && child.sharedWith(me)) {
    return _leaveChild(context, ref, child, me);
  }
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
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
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
    if (context.mounted) _showMessage(context, 'parent.deleteChildError'.tr());
  }
}

Future<void> _leaveChild(
  BuildContext context,
  WidgetRef ref,
  Child child,
  String me,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('parent.coParent.leaveTitle'.tr(args: [child.firstName])),
      content: Text('parent.coParent.leaveText'.tr()),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('parent.coParent.leave'.tr()),
        ),
      ],
    ),
  );
  final repository = ref.read(childRepositoryProvider);
  if (confirmed != true || repository == null) return;
  try {
    await repository.removeParent(child, me);
    await ref.read(selectedChildIdProvider.notifier).select(null);
  } catch (_) {
    if (context.mounted) {
      _showMessage(context, 'parent.coParent.removeError'.tr());
    }
  }
}

/// « 6 ans · Français ».
String childSubtitle(Child child) {
  final language = child.language == 'ar'
      ? 'common.arabic'.tr()
      : 'common.french'.tr();
  return 'parent.childAgeLanguage'.tr(args: ['${child.age}', language]);
}
