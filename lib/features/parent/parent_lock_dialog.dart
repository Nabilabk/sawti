import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sync/sync_service.dart';
import 'auth_service.dart';
import 'lock/pin_pad.dart';
import 'lock/pin_store.dart';

/// Verrou de l'espace parent. Renvoie `true` si l'espace peut s'ouvrir.
///
/// - Personne n'est connecté : `true`, l'espace parent affiche alors
///   l'écran de connexion, qui demande déjà le mot de passe.
/// - Un code parent existe : il faut le taper (clavier mélangé).
/// - Pas encore de code, ou « Code oublié ? » : le mot de passe du compte,
///   puis un nouveau code.
Future<bool> showParentLock(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  // Après un redémarrage, la session Firebase est relue en arrière-plan :
  // l'attendre, sinon l'espace parent s'ouvrirait sans code.
  final uid = await container.read(authServiceProvider).restoredUid();
  if (uid == null) return true;
  final store = container.read(pinStoreProvider);

  if (await store.hasPin(uid)) {
    if (!context.mounted) return false;
    final result = await showDialog<ParentLockResult>(
      context: context,
      builder: (context) => PinLockDialog(uid: uid, store: store),
    );
    if (result != ParentLockResult.forgot) {
      return result == ParentLockResult.unlocked;
    }
  }

  if (!context.mounted) return false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => const PasswordConfirmDialog(),
  );
  if (confirmed != true || !context.mounted) return false;
  return showCreatePinDialog(context, uid: uid);
}

/// Choisir (ou changer) le code parent : le taper deux fois.
Future<bool> showCreatePinDialog(
  BuildContext context, {
  required String uid,
}) async {
  final store = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(pinStoreProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final created = await showDialog<bool>(
    context: context,
    builder: (context) => CreatePinDialog(uid: uid, store: store),
  );
  if (created == true) {
    messenger?.showSnackBar(SnackBar(content: Text('parent.lockCreated'.tr())));
  }
  return created ?? false;
}

enum ParentLockResult { unlocked, forgot }

/// Juste après la connexion d'un parent : s'il n'a pas encore de code sur
/// ce téléphone, il le choisit tout de suite (le mot de passe vient d'être
/// tapé). Ensuite, l'app s'ouvre côté enfant et le code n'est demandé que
/// pour revenir dans l'espace parent.
class FirstPinPrompt extends ConsumerStatefulWidget {
  const FirstPinPrompt({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<FirstPinPrompt> createState() => _FirstPinPromptState();
}

class _FirstPinPromptState extends ConsumerState<FirstPinPrompt> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askIfMissing());
  }

  Future<void> _askIfMissing() async {
    final uid = ref.read(authServiceProvider).currentUid;
    if (uid == null) return;
    if (await ref.read(pinStoreProvider).hasPin(uid)) return;
    if (!mounted) return;
    await showCreatePinDialog(context, uid: uid);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Saisie du code parent. Après 3 erreurs, le clavier se bloque et un
/// compte à rebours s'affiche.
class PinLockDialog extends StatefulWidget {
  const PinLockDialog({super.key, required this.uid, required this.store});

  final String uid;
  final PinStore store;

  @override
  State<PinLockDialog> createState() => _PinLockDialogState();
}

class _PinLockDialogState extends State<PinLockDialog> {
  int _attempt = 0;
  bool _busy = false;
  String? _error;
  DateTime? _lockedUntil;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    widget.store.lockedUntil(widget.uid).then((until) {
      if (mounted && until != null) _lock(until);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _lock(DateTime until) {
    setState(() {
      _lockedUntil = until;
      _error = null;
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (!DateTime.now().isBefore(_lockedUntil!)) {
          _lockedUntil = null;
          _ticker?.cancel();
        }
      });
    });
  }

  Future<void> _check(String pin) async {
    if (_busy) return;
    _busy = true;
    final result = await widget.store.check(widget.uid, pin);
    _busy = false;
    if (!mounted) return;
    switch (result) {
      case PinAccepted():
        Navigator.of(context).pop(ParentLockResult.unlocked);
        return;
      case PinRejected(:final triesLeft):
        setState(() => _error = 'parent.lockWrongPin'.tr(args: ['$triesLeft']));
      case PinLocked(:final until):
        _lock(until);
    }
    // Clavier vidé et mélangé à nouveau.
    setState(() => _attempt++);
  }

  String _remaining() {
    final left = _lockedUntil!.difference(DateTime.now());
    final seconds = (left.inMilliseconds / 1000).ceil().clamp(0, 1 << 30);
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '${seconds ~/ 60}:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = _lockedUntil != null;
    final message = locked
        ? 'parent.lockLocked'.tr(args: [_remaining()])
        : _error;

    return AlertDialog(
      title: Text('parent.lockEnterPin'.tr(), textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PinPad(
              key: ValueKey(_attempt),
              enabled: !locked,
              onCompleted: _check,
            ),
            if (message != null) ...[
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(ParentLockResult.forgot),
          child: Text('parent.lockForgot'.tr()),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
      ],
    );
  }
}

/// Le mot de passe du compte, avant de choisir un nouveau code parent.
class PasswordConfirmDialog extends ConsumerStatefulWidget {
  const PasswordConfirmDialog({super.key});

  @override
  ConsumerState<PasswordConfirmDialog> createState() =>
      _PasswordConfirmDialogState();
}

class _PasswordConfirmDialogState extends ConsumerState<PasswordConfirmDialog> {
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'auth.passwordRequired'.tr());
      return;
    }
    if (ref.read(connectivityProvider).value == false) {
      setState(() => _error = 'parent.lockPasswordOffline'.tr());
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).reauthenticate(_password.text);
      if (mounted) Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: Text('parent.lockPasswordTitle'.tr()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('parent.lockPasswordText'.tr()),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              enabled: !_loading,
              decoration: InputDecoration(
                labelText: 'parent.lockPassword'.tr(),
                errorText: _error,
              ),
              onSubmitted: (_) => _confirm(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: _loading ? null : _confirm,
          child: _loading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('parent.lockContinue'.tr()),
        ),
      ],
    );
  }
}

/// Nouveau code : taper 4 chiffres, puis les retaper.
class CreatePinDialog extends StatefulWidget {
  const CreatePinDialog({super.key, required this.uid, required this.store});

  final String uid;
  final PinStore store;

  @override
  State<CreatePinDialog> createState() => _CreatePinDialogState();
}

class _CreatePinDialogState extends State<CreatePinDialog> {
  String? _first;
  int _step = 0;
  String? _error;

  Future<void> _entered(String pin) async {
    if (_first == null) {
      setState(() {
        _first = pin;
        _error = null;
        _step++;
      });
      return;
    }
    if (pin != _first) {
      setState(() {
        _first = null;
        _error = 'parent.lockMismatch'.tr();
        _step++;
      });
      return;
    }
    await widget.store.setPin(widget.uid, pin);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(
        (_first == null ? 'parent.lockCreateTitle' : 'parent.lockConfirmTitle')
            .tr(),
        textAlign: TextAlign.center,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('parent.lockCreateHint'.tr(), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            PinPad(key: ValueKey(_step), shuffle: false, onCompleted: _entered),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr()),
        ),
      ],
    );
  }
}
