import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/models/child.dart';
import '../../data/models/invitation.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import 'auth_service.dart';

/// Les parents de l'enfant actif : celui qui a créé la fiche et les
/// co-parents, qui ont les mêmes droits. « Inviter l'autre parent » donne
/// un code à 6 chiffres (48 h) ; chaque parent peut retirer l'accès d'un
/// co-parent, et un co-parent peut quitter la fiche.
class CoParentsScreen extends ConsumerStatefulWidget {
  const CoParentsScreen({super.key});

  @override
  ConsumerState<CoParentsScreen> createState() => _CoParentsScreenState();
}

class _CoParentsScreenState extends ConsumerState<CoParentsScreen> {
  bool _inviting = false;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _invite(Child child) async {
    final repository = ref.read(therapistRepositoryProvider);
    if (repository == null) return;
    setState(() => _inviting = true);
    try {
      final invitation = await repository.createInvitation(
        child,
        forParent: true,
      );
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => _CodeDialog(invitation: invitation),
        );
      }
    } on InvitationException catch (error) {
      _showMessage(error.messageKey.tr());
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  Future<void> _remove(Child child, String uid, String name) async {
    final me = ref.read(authServiceProvider).currentUid;
    final leaving = uid == me;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          leaving
              ? 'parent.coParent.leaveTitle'.tr(args: [child.firstName])
              : 'parent.coParent.removeTitle'.tr(args: [name]),
        ),
        content: Text(
          leaving
              ? 'parent.coParent.leaveText'.tr()
              : 'parent.coParent.removeText'.tr(args: [child.firstName]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              leaving
                  ? 'parent.coParent.leave'.tr()
                  : 'parent.coParent.remove'.tr(),
            ),
          ),
        ],
      ),
    );
    final repository = ref.read(childRepositoryProvider);
    if (confirmed != true || repository == null) return;
    try {
      await repository.removeParent(child, uid);
      if (leaving) {
        await ref.read(selectedChildIdProvider.notifier).select(null);
      }
    } catch (_) {
      _showMessage('parent.coParent.removeError'.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final me = ref.watch(authServiceProvider).currentUid ?? '';
    final myName = ref.watch(currentParentProvider).value?.name ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text('parent.coParent.title'.tr(args: [child?.firstName ?? ''])),
      ),
      floatingActionButton: child == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _inviting ? null : () => _invite(child),
              icon: _inviting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.group_add_outlined),
              label: Text('parent.coParent.invite'.tr()),
            ),
      body: SafeArea(
        child: child == null
            ? Center(child: Text('progress.noChild'.tr()))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  Text(
                    'parent.coParent.intro'.tr(args: [child.firstName]),
                    style: ParentTheme.body(15, color: ParentColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  // Celui qui a créé la fiche.
                  _ParentTile(
                    name: child.sharedWith(me)
                        ? 'parent.coParent.owner'.tr()
                        : 'parent.coParent.you'.tr(args: [myName]),
                    subtitle: 'parent.coParent.ownerHint'.tr(),
                  ),
                  for (final uid in child.parents)
                    _ParentTile(
                      name: uid == me
                          ? 'parent.coParent.you'.tr(args: [myName])
                          : (child.parentNames[uid]?.isNotEmpty ?? false)
                          ? child.parentNames[uid]!
                          : 'parent.coParent.unknown'.tr(),
                      subtitle: 'parent.coParent.coParentHint'.tr(),
                      action: uid == me
                          ? 'parent.coParent.leave'.tr()
                          : 'parent.coParent.remove'.tr(),
                      onAction: () =>
                          _remove(child, uid, child.parentNames[uid] ?? ''),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'parent.coParent.pinHint'.tr(),
                    style: ParentTheme.body(13, color: ParentColors.textMuted),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ParentTile extends StatelessWidget {
  const _ParentTile({
    required this.name,
    required this.subtitle,
    this.action,
    this.onAction,
  });

  final String name;
  final String subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ParentCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: const IconBadge(icon: Icons.family_restroom_outlined),
          title: Text(name),
          subtitle: Text(subtitle),
          trailing: action == null
              ? null
              : TextButton(onPressed: onAction, child: Text(action)),
        ),
      ),
    );
  }
}

/// Le code à donner à l'autre parent, et sa date de fin.
class _CodeDialog extends StatelessWidget {
  const _CodeDialog({required this.invitation});

  final Invitation invitation;

  @override
  Widget build(BuildContext context) {
    final until = DateFormat.MMMEd(context.locale.toString())
        .add_Hm()
        .format(invitation.expiresAt);
    return AlertDialog(
      title: Text('therapist.codeTitle'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'parent.coParent.codeHelp'.tr(args: [invitation.childName]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          SelectableText(
            invitation.code,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(letterSpacing: 8, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'therapist.codeValidUntil'.tr(args: [until]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: invitation.code));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('therapist.codeCopied'.tr())),
              );
            }
          },
          icon: const Icon(Icons.copy),
          label: Text('therapist.copy'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('therapist.done'.tr()),
        ),
      ],
    );
  }
}

/// « J'ai un code de l'autre parent » : rejoint l'enfant et le rend actif.
Future<void> showJoinChildDialog(BuildContext context) async {
  final childName = await showDialog<String>(
    context: context,
    builder: (context) => const _JoinDialog(),
  );
  if (childName == null || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('parent.coParent.joined'.tr(args: [childName]))),
  );
}

class _JoinDialog extends ConsumerStatefulWidget {
  const _JoinDialog();

  @override
  ConsumerState<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends ConsumerState<_JoinDialog> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final repository = ref.read(therapistRepositoryProvider);
    if (repository == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final name = ref.read(currentParentProvider).value?.name ?? '';
      final childName = await repository.joinWithCode(
        _code.text,
        asParent: true,
        name: name,
      );
      if (mounted) Navigator.of(context).pop(childName);
    } on InvitationException catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.messageKey.tr();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('parent.coParent.join'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('parent.coParent.joinHelp'.tr()),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            enabled: !_loading,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(letterSpacing: 8),
            decoration: InputDecoration(errorText: _error, counterText: ''),
            onSubmitted: (_) => _join(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: _loading ? null : _join,
          child: _loading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('parent.coParent.joinButton'.tr()),
        ),
      ],
    );
  }
}
