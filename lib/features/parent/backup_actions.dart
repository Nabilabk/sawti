import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/monitoring.dart';
import '../../core/widgets/soft_dialog.dart';
import '../../data/backup/child_backup.dart';
import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';

void _message(ScaffoldMessengerState messenger, String text) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Exporte les données de [child] (pictogrammes, routines, histoires,
/// progrès) dans un fichier JSON et ouvre le partage du téléphone.
Future<void> exportChildData(
  BuildContext context,
  WidgetRef ref,
  Child child,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final service = ref.read(backupServiceProvider);
  if (service == null) return;
  _message(messenger, 'backup.exporting'.tr());
  try {
    final backup = await service.export(child);
    final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final safeName = child.firstName.replaceAll(RegExp(r'[^\w]+'), '_');
    final fileName = 'sawti_${safeName}_$date.json';
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsString(backup.toJson(), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        fileNameOverrides: [fileName],
        subject: 'backup.shareSubject'.tr(args: [child.firstName]),
      ),
    );
    messenger.hideCurrentSnackBar();
  } catch (error, stack) {
    Monitoring.reportError(error, stack, reason: 'Export JSON');
    _message(messenger, 'backup.exportError'.tr());
  }
}

/// Choisit un fichier de sauvegarde et recrée l'enfant sur ce compte
/// (restauration, ou transfert depuis un autre compte).
Future<void> importChildData(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final service = ref.read(backupServiceProvider);
  if (service == null) return;
  final ChildBackup backup;
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return;
    backup = ChildBackup.fromJson(utf8.decode(await file.readAsBytes()));
  } on BackupException catch (error) {
    _message(messenger, error.messageKey.tr());
    return;
  } catch (error, stack) {
    Monitoring.reportError(error, stack, reason: 'Import JSON');
    _message(messenger, 'backup.error.format'.tr());
    return;
  }
  if (!context.mounted) return;
  final confirmed = await showSoftDialog(
    context: context,
    title: 'backup.importTitle'.tr(args: [backup.firstName]),
    message: 'backup.importSummary'.tr(
      args: [
        '${backup.count('pictograms')}',
        '${backup.count('routines')}',
        '${backup.count('stories')}',
        '${backup.count('progress')}',
      ],
    ),
    confirmLabel: 'backup.importConfirm'.tr(),
    cancelLabel: 'common.cancel'.tr(),
  );
  if (!confirmed) return;
  try {
    final childId = await service.import(backup);
    await ref.read(selectedChildIdProvider.notifier).select(childId);
    _message(messenger, 'backup.imported'.tr(args: [backup.firstName]));
  } catch (error, stack) {
    Monitoring.reportError(error, stack, reason: 'Import JSON');
    _message(messenger, 'backup.importError'.tr());
  }
}
