import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/language_sync.dart';

import 'package:go_router/go_router.dart';

import '../../../app/parent_theme.dart';
import '../../../app/router.dart';
import '../../../core/monitoring.dart';
import '../../../core/widgets/child_avatar.dart';
import '../../../data/repositories/child_repository.dart';
import '../auth_service.dart';
import '../backup_actions.dart';
import '../child_actions.dart';
import '../co_parents_screen.dart';
import '../delete_account_dialog.dart';
import '../parent_lock_dialog.dart';
import 'parent_space_widgets.dart';

/// Onglet « Compte » : profil du parent, enfants, thérapeutes, langue,
/// retour à l'espace enfant, déconnexion et suppression du compte.
class AccountTab extends ConsumerWidget {
  const AccountTab({super.key});

  /// Envoie une erreur de test à Crashlytics, après confirmation (étape 3
  /// de la configuration Firebase, et démonstration).
  Future<void> _confirmTestCrash(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!Monitoring.isActive) {
      messenger.showSnackBar(
        SnackBar(content: Text('space.account.testCrashReleaseOnly'.tr())),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('space.account.testCrashTitle'.tr()),
        content: Text('space.account.testCrashText'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('space.account.testCrashSend'.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    messenger.showSnackBar(
      SnackBar(content: Text('space.account.testCrashSent'.tr())),
    );
    Monitoring.throwTestException();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parent = ref.watch(currentParentProvider).value;
    final children = ref.watch(childrenProvider).value ?? const [];
    final selected = ref.watch(selectedChildProvider);
    final name = parent?.name ?? '';

    return ParentPage(
      children: [
        PageHeader(title: 'space.nav.account'.tr()),
        const SizedBox(height: 16),
        // Appui long sur le profil : test Crashlytics (caché aux parents).
        GestureDetector(
          onLongPress: () => _confirmTestCrash(context),
          child: ParentCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: ParentColors.accentSoft,
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: ParentTheme.display(20, color: ParentColors.ink),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: ParentTheme.body(17, weight: FontWeight.w600),
                      ),
                      if (parent != null)
                        Text(
                          parent.email,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Overline('space.account.children'.tr()),
        const SizedBox(height: 8),
        ParentCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final child in children) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: ChildAvatar(
                    firstName: child.firstName,
                    photo: child.photo,
                    avatar: child.avatar,
                  ),
                  title: Text(child.firstName),
                  subtitle: Text(
                    child.id == selected?.id
                        ? '${childSubtitle(child)} · ${'space.account.active'.tr()}'
                        : childSubtitle(child),
                  ),
                  onTap: () => ref
                      .read(selectedChildIdProvider.notifier)
                      .select(child.id),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'space.more'.tr(),
                    onSelected: (value) async {
                      switch (value) {
                        case 'edit':
                          await editChild(context, ref, child);
                        case 'setup':
                          await redoSmartSetup(context, child);
                        case 'emergency':
                          await ref
                              .read(selectedChildIdProvider.notifier)
                              .select(child.id);
                          if (context.mounted) {
                            await context.push(AppRoutes.emergencyCard);
                          }
                        case 'parents':
                          await ref
                              .read(selectedChildIdProvider.notifier)
                              .select(child.id);
                          if (context.mounted) {
                            await context.push(AppRoutes.coParents);
                          }
                        default:
                          await deleteChild(context, ref, child);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('common.edit'.tr()),
                      ),
                      PopupMenuItem(
                        value: 'setup',
                        child: Text('setup.redo'.tr()),
                      ),
                      PopupMenuItem(
                        value: 'emergency',
                        child: Text('emergency.title'.tr()),
                      ),
                      PopupMenuItem(
                        value: 'parents',
                        child: Text('parent.coParent.open'.tr()),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          // Co-parent : il quitte la fiche de l'autre parent.
                          child.sharedWith(
                                ref.read(authServiceProvider).currentUid ?? '',
                              )
                              ? 'parent.coParent.leave'.tr()
                              : 'common.delete'.tr(),
                          style: const TextStyle(color: ParentColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
              ],
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(icon: Icons.add),
                title: Text('space.addChild'.tr()),
                onTap: () => addChild(context, ref),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(icon: Icons.vpn_key_outlined),
                title: Text('parent.coParent.join'.tr()),
                subtitle: Text('parent.coParent.joinSubtitle'.tr()),
                onTap: () => showJoinChildDialog(context),
              ),
            ],
          ),
        ),
        if (selected != null) ...[
          const SizedBox(height: 24),
          Overline('space.account.followUp'.tr()),
          const SizedBox(height: 8),
          ParentCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const IconBadge(
                icon: Icons.medical_services_outlined,
                background: ParentColors.greenSoft,
                foreground: ParentColors.green,
              ),
              title: Text(
                'parent.childTherapists'.tr(args: [selected.firstName]),
              ),
              subtitle: Text(
                'space.account.therapistsCount'.tr(
                  args: ['${selected.therapists.length}'],
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.therapists),
            ),
          ),
          const SizedBox(height: 8),
          ParentCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const IconBadge(
                icon: Icons.emergency_outlined,
                background: Color(0xFFFDECEA),
                foreground: ParentColors.error,
              ),
              title: Text('emergency.title'.tr()),
              subtitle: Text('emergency.tile_hint'.tr()),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.emergencyCard),
            ),
          ),
          const SizedBox(height: 8),
          ParentCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const IconBadge(icon: Icons.auto_fix_high_rounded),
              title: Text('setup.redo'.tr()),
              subtitle: Text('setup.redo_hint'.tr()),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => redoSmartSetup(context, selected),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Overline('backup.section'.tr()),
        const SizedBox(height: 8),
        ParentCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (selected != null) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const IconBadge(icon: Icons.ios_share),
                  title: Text('backup.export'.tr(args: [selected.firstName])),
                  subtitle: Text('backup.exportHint'.tr()),
                  onTap: () => exportChildData(context, ref, selected),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(icon: Icons.file_open_outlined),
                title: Text('backup.import'.tr()),
                subtitle: Text('backup.importHint'.tr()),
                onTap: () => importChildData(context, ref),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Overline('space.account.preferences'.tr()),
        const SizedBox(height: 8),
        ParentCard(
          child: Row(
            children: [
              const IconBadge(icon: Icons.translate),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'common.language'.tr(),
                  style: ParentTheme.body(15, weight: FontWeight.w600),
                ),
              ),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'fr', label: Text('common.french'.tr())),
                  ButtonSegment(value: 'ar', label: Text('common.arabic'.tr())),
                ],
                selected: {context.locale.languageCode},
                // Langue de l'espace parent ; l'espace enfant suit la
                // langue du profil de l'enfant.
                onSelectionChanged: (value) =>
                    ref.read(parentLanguageProvider.notifier).set(value.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ParentCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const IconBadge(icon: Icons.tune),
            title: Text('settings.title'.tr()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.settings),
          ),
        ),
        const SizedBox(height: 12),
        ParentCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const IconBadge(icon: Icons.pin_outlined),
            title: Text('parent.lockPinTile'.tr()),
            subtitle: Text('parent.lockPinTileHint'.tr()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              final uid = ref.read(authServiceProvider).currentUid;
              if (uid != null) showCreatePinDialog(context, uid: uid);
            },
          ),
        ),
        const SizedBox(height: 12),
        ParentCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const IconBadge(icon: Icons.help_outline),
            title: Text('help.open'.tr()),
            subtitle: Text('help.openHint'.tr()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.help),
          ),
        ),
        const SizedBox(height: 12),
        ParentCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const IconBadge(icon: Icons.info_outline),
            title: Text('about.title'.tr()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.about),
          ),
        ),
        const SizedBox(height: 24),
        Overline('space.account.app'.tr()),
        const SizedBox(height: 8),
        ParentCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(
                  icon: Icons.child_care_outlined,
                  background: ParentColors.amberSoft,
                  foreground: ParentColors.amber,
                ),
                title: Text('space.childSpace'.tr()),
                subtitle: Text('space.account.childSpaceHint'.tr()),
                onTap: () => context.go(AppRoutes.home),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(icon: Icons.logout),
                title: Text('parent.logout'.tr()),
                onTap: () => ref.read(authServiceProvider).signOut(),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(
                  icon: Icons.delete_outline,
                  background: Color(0xFFFDECEA),
                  foreground: ParentColors.error,
                ),
                title: Text(
                  'parent.deleteAccount'.tr(),
                  style: ParentTheme.body(
                    15,
                    weight: FontWeight.w600,
                    color: ParentColors.error,
                  ),
                ),
                onTap: () => showDeleteAccountDialog(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
