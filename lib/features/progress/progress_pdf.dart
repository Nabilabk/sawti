import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/monitoring.dart';
import '../../data/models/progress.dart';
import '../../data/repositories/progress_repository.dart';
import 'progress_labels.dart';

/// Les polices du PDF : Noto Sans (latin) et Noto Sans Arabic, chargées
/// depuis Google Fonts (puis gardées en cache par `printing`). Sans
/// Internet, on garde la police par défaut (l'arabe ne s'affichera pas).
Future<pw.ThemeData> loadPdfTheme() async {
  try {
    final base = await PdfGoogleFonts.notoSansRegular();
    final bold = await PdfGoogleFonts.notoSansBold();
    final arabic = await PdfGoogleFonts.notoSansArabicRegular();
    return pw.ThemeData.withFont(
      base: base,
      bold: bold,
      fontFallback: [arabic],
    );
  } catch (error) {
    debugPrint('Polices du PDF indisponibles : $error');
    return pw.ThemeData.base();
  }
}

/// Le bilan de la semaine qui commence le lundi [week], en PDF : graphique
/// des étoiles, indicateurs et activités. Les textes sont dans la langue
/// actuelle de l'app ([locale] : `fr` ou `ar`).
Future<Uint8List> buildProgressPdf({
  required String childName,
  required List<Progress> all,
  required DateTime week,
  required String locale,
  pw.ThemeData? theme,
}) async {
  final stats = ProgressStats.forWeek(all, week);
  final lastDay = DateTime(week.year, week.month, week.day + 6);
  final rtl = locale.startsWith('ar');
  final average = stats.averageRoutineDuration;
  final dayFormat = DateFormat.E(locale);
  final dateFormat = DateFormat.MMMEd(locale).add_Hm();

  final document = pw.Document(
    title: 'progress.pdfTitle'.tr(args: [childName]),
    author: 'Sawti',
  );

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: theme ?? await loadPdfTheme(),
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      margin: const pw.EdgeInsets.all(32),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text(
          'progress.pdfFooter'.tr(
            args: [DateFormat.yMMMd(locale).format(DateTime.now())],
          ),
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ),
      build: (context) => [
        pw.Text(
          'progress.pdfTitle'.tr(args: [childName]),
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'progress.weekRange'.tr(
            args: [
              DateFormat.yMMMd(locale).format(week),
              DateFormat.yMMMd(locale).format(lastDay),
            ],
          ),
          style: const pw.TextStyle(fontSize: 13, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 20),
        _sectionTitle('progress.starsPerDay'.tr()),
        _starsChart(stats.starsPerDay, week, dayFormat),
        pw.SizedBox(height: 20),
        _sectionTitle('progress.pdfIndicators'.tr()),
        _table([
          [
            'progress.totalStars'.tr(args: ['${ProgressStats.sumStars(all)}']),
            '',
          ],
          ['progress.starsThisWeek'.tr(), '${stats.weekStars}'],
          ['progress.routinesDone'.tr(), '${stats.routinesDone}'],
          ['progress.gamesPlayed'.tr(), '${stats.gamesPlayed}'],
          [
            'progress.averageRoutineTime'.tr(),
            average == null ? '-' : durationLabel(average),
          ],
        ]),
        pw.SizedBox(height: 20),
        _sectionTitle('progress.bestScores'.tr()),
        stats.bestScoreByGame.isEmpty
            ? pw.Text('progress.noGames'.tr())
            : _table([
                for (final entry in stats.bestScoreByGame.entries)
                  [
                    gameLabel(entry.key),
                    'progress.scoreOutOf10'.tr(args: ['${entry.value}']),
                  ],
              ]),
        pw.SizedBox(height: 20),
        _sectionTitle('progress.pdfActivities'.tr()),
        stats.weekActivities.isEmpty
            ? pw.Text('progress.noActivities'.tr())
            : _table([
                [
                  'progress.pdfDate'.tr(),
                  'progress.pdfActivity'.tr(),
                  'progress.pdfScore'.tr(),
                  'progress.pdfStars'.tr(),
                ],
                for (final activity in stats.weekActivities)
                  [
                    dateFormat.format(activity.date),
                    activityLabel(activity),
                    activity.isGame ? '${activity.score}/10' : '-',
                    '${activity.stars}/3',
                  ],
              ], header: true),
      ],
    ),
  );
  return document.save();
}

pw.Widget _sectionTitle(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 8),
    child: pw.Text(
      text,
      style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
    ),
  );
}

pw.Widget _table(List<List<String>> rows, {bool header = false}) {
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    children: [
      for (final (index, row) in rows.indexed)
        pw.TableRow(
          decoration: header && index == 0
              ? const pw.BoxDecoration(color: PdfColors.grey200)
              : null,
          children: [
            for (final cell in row)
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Text(
                  cell,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: header && index == 0
                        ? pw.FontWeight.bold
                        : pw.FontWeight.normal,
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}

/// Barres dessinées à la main : une par jour, hauteur selon les étoiles.
pw.Widget _starsChart(
  List<int> starsPerDay,
  DateTime week,
  DateFormat dayFormat,
) {
  const maxHeight = 110.0;
  final most = math.max(1, starsPerDay.fold(0, math.max));
  return pw.Container(
    height: maxHeight + 40,
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
      children: [
        for (var i = 0; i < 7; i++)
          pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Text(
                '${starsPerDay[i]}',
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 2),
              pw.Container(
                width: 26,
                height: math.max(2, maxHeight * starsPerDay[i] / most),
                decoration: const pw.BoxDecoration(
                  color: PdfColors.amber,
                  borderRadius: pw.BorderRadius.vertical(
                    top: pw.Radius.circular(4),
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                dayFormat.format(DateTime(week.year, week.month, week.day + i)),
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Crée le bilan de la semaine [week] et ouvre le partage. En cas
/// d'erreur, un message s'affiche (et l'erreur part dans Crashlytics).
Future<void> exportWeekPdf(
  BuildContext context, {
  required String childName,
  required List<Progress> all,
  required DateTime week,
}) async {
  final locale = context.locale.toString();
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await buildProgressPdf(
      childName: childName,
      all: all,
      week: week,
      locale: locale,
    );
    await shareProgressPdf(bytes, childName);
  } catch (error, stack) {
    Monitoring.reportError(error, stack, reason: 'Export PDF');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('progress.exportError'.tr())));
  }
}

/// Ouvre le partage du téléphone (WhatsApp, e-mail...) avec le PDF.
Future<void> shareProgressPdf(Uint8List bytes, String childName) {
  final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final safeName = childName.replaceAll(RegExp(r'[^\w]+'), '_');
  return Printing.sharePdf(
    bytes: bytes,
    filename: 'progres_${safeName}_$date.pdf',
  );
}
