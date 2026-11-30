import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/parent_theme.dart';
import '../../data/models/progress.dart';
import '../../data/repositories/progress_repository.dart';
import 'progress_labels.dart';

/// Les types d'activité qu'on peut exporter, dans l'ordre des filtres.
const List<String> exportTypes = [
  progressTypeRoutine,
  progressTypeGame,
  progressTypeCounting,
  progressTypeStory,
  progressTypeSentence,
  progressTypeDrawing,
  progressTypeBonus,
];

/// Les périodes proposées avant l'export.
enum ExportPeriod { thisWeek, lastWeek, days30, days90, all, custom }

/// Le début et la fin (exclue) d'une [period] le [today] ; `null` pour
/// « tout ». [custom] : la plage choisie dans le calendrier.
DateTimeRange? periodRange(
  ExportPeriod period,
  DateTime today, {
  DateTimeRange? custom,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final tomorrow = day.add(const Duration(days: 1));
  final monday = weekStart(today);
  return switch (period) {
    ExportPeriod.thisWeek => DateTimeRange(start: monday, end: tomorrow),
    ExportPeriod.lastWeek => DateTimeRange(
      start: monday.subtract(const Duration(days: 7)),
      end: monday,
    ),
    ExportPeriod.days30 => DateTimeRange(
      start: tomorrow.subtract(const Duration(days: 30)),
      end: tomorrow,
    ),
    ExportPeriod.days90 => DateTimeRange(
      start: tomorrow.subtract(const Duration(days: 90)),
      end: tomorrow,
    ),
    ExportPeriod.all => null,
    ExportPeriod.custom =>
      custom == null
          ? null
          : DateTimeRange(
              start: custom.start,
              end: DateTime(
                custom.end.year,
                custom.end.month,
                custom.end.day,
              ).add(const Duration(days: 1)),
            ),
  };
}

/// Les activités de [all] dans [range] (toutes si `null`) et de l'un des
/// [types], de la plus ancienne à la plus récente.
List<Progress> filterProgress(
  List<Progress> all, {
  DateTimeRange? range,
  required Set<String> types,
}) {
  return [
    for (final p in all)
      if (types.contains(p.type) &&
          (range == null ||
              (!p.date.isBefore(range.start) && p.date.isBefore(range.end))))
        p,
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// Le tableau exporté : une ligne d'en-tête (date, type, nom, score,
/// étoiles) puis une ligne par activité.
List<List<Object>> progressRows(List<Progress> activities) {
  final date = DateFormat('yyyy-MM-dd HH:mm');
  return [
    [
      'export.columns.date'.tr(),
      'export.columns.type'.tr(),
      'export.columns.name'.tr(),
      'export.columns.score'.tr(),
      'export.columns.stars'.tr(),
    ],
    for (final p in activities)
      [
        date.format(p.date),
        'export.types.${p.type}'.tr(),
        activityLabel(p),
        p.score,
        p.stars,
      ],
  ];
}

/// Le fichier CSV pour Excel : UTF-8 avec BOM (accents et arabe lisibles),
/// séparateur `;` (Excel en français), fins de ligne `\r\n`.
Uint8List progressCsvBytes(List<Progress> activities) =>
    utf8.encode(excel.encode(progressRows(activities)));

/// « Exporter en CSV » : choisir la période et les types, puis partager le
/// fichier (mail, Drive…). Pour le parent comme pour le thérapeute.
Future<void> showCsvExport(
  BuildContext context, {
  required ChildKey childKey,
  required String childName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: ParentColors.surface,
    builder: (_) => _CsvExportSheet(childKey: childKey, childName: childName),
  );
}

class _CsvExportSheet extends ConsumerStatefulWidget {
  const _CsvExportSheet({required this.childKey, required this.childName});

  final ChildKey childKey;
  final String childName;

  @override
  ConsumerState<_CsvExportSheet> createState() => _CsvExportSheetState();
}

class _CsvExportSheetState extends ConsumerState<_CsvExportSheet> {
  ExportPeriod _period = ExportPeriod.days30;
  DateTimeRange? _custom;
  final Set<String> _types = {...exportTypes};
  bool _sharing = false;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: _custom,
    );
    if (range != null) {
      setState(() {
        _custom = range;
        _period = ExportPeriod.custom;
      });
    }
  }

  Future<void> _share(List<Progress> rows) async {
    setState(() => _sharing = true);
    try {
      final day = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final safeName = widget.childName.replaceAll(RegExp(r'[^\w\-]+'), '_');
      await SharePlus.instance.share(
        ShareParams(
          text: 'export.share_text'.tr(args: [widget.childName]),
          files: [
            XFile.fromData(
              progressCsvBytes(rows),
              mimeType: 'text/csv',
              name: 'progres-$safeName-$day.csv',
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('export.error'.tr())));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all =
        ref.watch(childProgressProvider(widget.childKey)).value ??
        const <Progress>[];
    final range = periodRange(_period, DateTime.now(), custom: _custom);
    final rows = filterProgress(all, range: range, types: _types);
    final days = DateFormat.yMMMd(context.locale.toString());

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'export.title'.tr(args: [widget.childName]),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'export.intro'.tr(),
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            ),
            const SizedBox(height: 16),
            SectionHeader(title: 'export.period'.tr()),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final period in ExportPeriod.values)
                  ChoiceChip(
                    label: Text(
                      period == ExportPeriod.custom && _custom != null
                          ? '${days.format(_custom!.start)} – '
                                '${days.format(_custom!.end)}'
                          : 'export.periods.${period.name}'.tr(),
                    ),
                    selected: _period == period,
                    onSelected: (_) => period == ExportPeriod.custom
                        ? _pickRange()
                        : setState(() => _period = period),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SectionHeader(title: 'export.activity_types'.tr()),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in exportTypes)
                  FilterChip(
                    label: Text('export.types.$type'.tr()),
                    selected: _types.contains(type),
                    onSelected: (on) => setState(
                      () => on ? _types.add(type) : _types.remove(type),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'export.count'.tr(args: ['${rows.length}']),
              style: ParentTheme.body(15, weight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: rows.isEmpty || _sharing ? null : () => _share(rows),
              icon: _sharing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.table_view_outlined),
              label: Text('export.button'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
