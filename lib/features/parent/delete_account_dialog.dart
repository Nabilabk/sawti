import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/child_repository.dart';
import '../../data/sync/sync_service.dart';
import 'auth_service.dart';
import 'lock/pin_store.dart';

/// « Supprimer mon compte et mes données » : explique ce qui sera
/// supprimé, redemande le mot de passe, puis supprime tout.
Future<void> showDeleteAccountDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _DeleteAccountDialog(),
  );
}

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'auth.passwordRequired'.tr());
      return;
    }
    if (ref.read(connectivityProvider).value == false) {
      setState(() => _error = 'parent.deleteAccountOffline'.tr());
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uid = ref.read(authServiceProvider).currentUid;
      await ref.read(authServiceProvider).deleteAccount(_password.text);
      if (uid != null) await ref.read(pinStoreProvider).clear(uid);
      await ref.read(selectedChildIdProvider.notifier).select(null);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = authErrorMessage(error).tr();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text('parent.deleteAccountTitle'.tr()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('parent.deleteAccountWarning'.tr()),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: true,
              enabled: !_loading,
              decoration: InputDecoration(
                labelText: 'parent.deleteAccountPassword'.tr(),
                errorText: _error,
              ),
              onSubmitted: (_) => _delete(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: colorScheme.error),
          onPressed: _loading ? null : _delete,
          child: _loading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('parent.deleteAccountConfirm'.tr()),
        ),
      ],
    );
  }
}
