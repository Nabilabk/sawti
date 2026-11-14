import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_provider.dart';

/// Fenêtre sans son ni animation brusque : elle apparaît en fondu, et
/// instantanément si le parent a coupé les animations.
/// Renvoie `true` si l'utilisateur confirme, `false` sinon.
Future<bool> showSoftDialog({
  required BuildContext context,
  required String title,
  String? message,
  required String confirmLabel,
  String? cancelLabel,
}) async {
  final settings = ProviderScope.containerOf(context).read(settingsProvider);

  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black38,
    transitionDuration: settings.duration(const Duration(milliseconds: 250)),
    pageBuilder: (context, _, _) => SoftDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
  return result ?? false;
}

/// Contenu de la fenêtre. À utiliser via [showSoftDialog].
class SoftDialog extends StatelessWidget {
  const SoftDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.message,
    this.cancelLabel,
  });

  final String title;
  final String? message;
  final String confirmLabel;
  final String? cancelLabel;

  @override
  Widget build(BuildContext context) {
    final text = message;
    final cancel = cancelLabel;

    return AlertDialog(
      title: Text(title),
      content: text == null ? null : Text(text),
      actions: [
        if (cancel != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancel),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}