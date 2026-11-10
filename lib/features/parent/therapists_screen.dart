import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/child.dart';
import '../../data/models/invitation.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/therapist_repository.dart';

/// Les thérapeutes de l'enfant actif : la liste de ceux qui ont accès (avec
/// « Retirer l'accès ») et le bouton « Inviter un thérapeute ».
class TherapistsScreen extends ConsumerStatefulWidget {
  const TherapistsScreen({super.key});

  @override
  ConsumerState<TherapistsScreen> createState() => _TherapistsScreenState();
}

class _TherapistsScreenState extends ConsumerState<TherapistsScreen> {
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
      final invitation = await repository.createInvitation(child);
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => _InvitationDialog(invitation: invitation),
        );
      }
    } on InvitationException catch (error) {
      _showMessage(error.messageKey.tr());
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  Future<void> _remove(Child child, String uid, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('therapist.removeTitle'.tr(args: [name])),
        content: Text(
          'therapist.removeConfirmation'.tr(args: [child.firstName]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('therapist.remove'.tr()),
          ),
        ],
      ),
    );
    final repository = ref.read(therapistRepositoryProvider);
    if (confirmed != true || repository == null) return;
    await repository.removeTherapist(child, uid);
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          child == null
              ? 'therapist.parentTitle'.tr(args: [''])
              : 'therapist.parentTitle'.tr(args: [child.firstName]),
        ),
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
                  : const Icon(Icons.person_add_alt_1),
              label: Text('therapist.invite'.tr()),
            ),
      body: SafeArea(
        child: child == null
            ? Center(child: Text('progress.noChild'.tr()))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  Text('therapist.parentIntro'.tr()),
                  const SizedBox(height: 16),
                  if (child.therapists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'therapist.noTherapists'.tr(),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final uid in child.therapists)
                    _TherapistTile(
                      uid: uid,
                      onRemove: (name) => _remove(child, uid, name),
                    ),
                ],
              ),
      ),
    );
  }
}

class _TherapistTile extends ConsumerWidget {
  const _TherapistTile({required this.uid, required this.onRemove});

  final String uid;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(therapistProfileProvider(uid)).value;
    final name = profile?.name.isNotEmpty == true
        ? profile!.name
        : 'therapist.unknownName'.tr();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.medical_services_outlined),
        title: Text(name),
        subtitle: profile == null ? null : Text(profile.email),
        trailing: TextButton(
          onPressed: () => onRemove(name),
          child: Text('therapist.remove'.tr()),
        ),
      ),
    );
  }
}

/// Affiche le code à donner au thérapeute et sa date de fin.
class _InvitationDialog extends StatelessWidget {
  const _InvitationDialog({required this.invitation});

  final Invitation invitation;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final until = DateFormat.MMMEd(locale)
        .add_Hm()
        .format(invitation.expiresAt);
    return AlertDialog(
      title: Text('therapist.codeTitle'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'therapist.codeHelp'.tr(args: [invitation.childName]),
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
