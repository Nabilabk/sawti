import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/monitoring.dart';
import '../../core/pdf_logo.dart';
import '../../data/models/goal.dart';
import '../../data/models/mood.dart';
import '../../data/models/progress.dart';
import '../../data/models/week_stats.dart';
import '../../data/repositories/progress_repository.dart';
import 'progress_labels.dart';
import 'report_extras.dart';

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

/// Le bilan de la semaine qui commence le lundi [week], en PDF : en-tête
/// (avatar, prénom, période), graphique des étoiles, indicateurs,
/// objectifs et avancement, humeurs, courbe sur 4 semaines, notes du
/// thérapeute et activités. Les textes sont dans la langue actuelle de
/// l'app ([locale] : `fr` ou `ar`).
Future<Uint8List> buildProgressPdf({
  required String childName,
  required List<Progress> all,
  required DateTime week,
  required String locale,
  pw.ThemeData? theme,
  ReportExtras extras = const ReportExtras(),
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
  final logo = await loadPdfLogo();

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
        _header(
          title: 'progress.pdfTitle'.tr(args: [childName]),
          period: 'progress.weekRange'.tr(
            args: [
              DateFormat.yMMMd(locale).format(week),
              DateFormat.yMMMd(locale).format(lastDay),
            ],
          ),
          avatar: extras.avatar,
          logo: logo,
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
        _sectionTitle('progress.pdfGoals'.tr()),
        _goals(extras.goals),
        pw.SizedBox(height: 20),
        _sectionTitle('stats.moodsTitle'.tr()),
        _moods(extras.moods, week, dayFormat),
        if (extras.trend.isNotEmpty) ...[
          pw.SizedBox(height: 20),
          _sectionTitle('progress.pdfTrend'.tr()),
          _trendChart(extras.trend, locale),
        ],
        pw.SizedBox(height: 20),
        _sectionTitle('progress.pdfNotes'.tr()),
        _notes(extras, dateFormat),
        pw.SizedBox(height: 20),
        _sectionTitle('progress.pdfCounting'.tr()),
        _counting(stats.weekActivities, extras),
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

/// En-tête : avatar (ou photo) de l'enfant, titre et période.
pw.Widget _header({
  required String title,
  required String period,
  Uint8List? avatar,
  pw.ImageProvider? logo,
}) {
  return pw.Row(
    children: [
      if (avatar != null) ...[
        pw.Container(
          width: 56,
          height: 56,
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(
            shape: pw.BoxShape.circle,
            border: pw.Border.all(color: PdfColors.grey400),
          ),
          child: pw.ClipOval(
            child: pw.Image(pw.MemoryImage(avatar), fit: pw.BoxFit.contain),
          ),
        ),
        pw.SizedBox(width: 14),
      ],
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              period,
              style: const pw.TextStyle(fontSize: 13, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      // Le logo de Sawti (version monochrome pour l'impression).
      if (logo != null)
        pw.SizedBox(width: 44, height: 44, child: pw.Image(logo)),
    ],
  );
}

/// Les objectifs de la semaine : type, activité, « 2 / 5 » et une barre.
pw.Widget _goals(List<Goal> goals) {
  if (goals.isEmpty) return pw.Text('progress.pdfNoGoals'.tr());
  return pw.Column(
    children: [
      for (final goal in goals)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 3,
                child: pw.Text(
                  '${'goals.types.${goal.type}'.tr()} · '
                  '${goalTargetLabel(goal.type, goal.target)}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                flex: 2,
                child: pw.Container(
                  height: 8,
                  alignment: pw.Alignment.centerLeft,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey200,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  // Partie faite / partie restante, en proportion.
                  child: pw.Row(
                    children: [
                      if (goal.done > 0)
                        pw.Expanded(
                          flex: goal.done.clamp(1, goal.count),
                          child: pw.Container(
                            decoration: pw.BoxDecoration(
                              color: goal.reached
                                  ? PdfColors.green700
                                  : PdfColors.blue600,
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      if (!goal.reached)
                        pw.Expanded(
                          flex: goal.count - goal.done.clamp(0, goal.count),
                          child: pw.SizedBox(),
                        ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.SizedBox(
                width: 80,
                child: pw.Text(
                  goal.reached
                      ? '${goal.count} / ${goal.count} (+$goalBonusStars)'
                      : '${goal.done} / ${goal.count}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Une case par jour : le jour et le nom de l'humeur (pas seulement une
/// couleur, pour l'impression en noir et blanc).
pw.Widget _moods(List<Mood?> moods, DateTime week, DateFormat dayFormat) {
  if (moods.every((m) => m == null)) return pw.Text('stats.noMoods'.tr());
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    children: [
      pw.TableRow(
        children: [
          for (var day = 0; day < 7; day++)
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(
                dayFormat.format(
                  DateTime(week.year, week.month, week.day + day),
                ),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      pw.TableRow(
        children: [
          for (final mood in moods)
            pw.Container(
              padding: const pw.EdgeInsets.all(4),
              color: mood == null ? null : _moodColor(mood.mood),
              child: pw.Text(
                mood == null ? '-' : 'calm.mood_${mood.mood}'.tr(),
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
        ],
      ),
    ],
  );
}

PdfColor _moodColor(String mood) => switch (mood) {
  moodContent => PdfColors.green100,
  moodTriste => PdfColors.blue100,
  moodColere => PdfColors.red100,
  moodPeur => PdfColors.purple100,
  _ => PdfColors.amber100,
};

/// Courbe sur 4 semaines : étoiles, routines terminées et parties jouées
/// (mêmes couleurs que l'écran, avec une légende).
pw.Widget _trendChart(List<WeekStats> weeks, String locale) {
  final series = <(String, PdfColor, int Function(WeekStats))>[
    ('stats.series.stars', PdfColor.fromInt(0xFF2A78D6), (w) => w.stars),
    ('stats.series.routines', PdfColor.fromInt(0xFFEB6834), (w) => w.routines),
    ('stats.series.games', PdfColor.fromInt(0xFF1BAF7A), (w) => w.games),
  ];
  var most = 3;
  for (final week in weeks) {
    for (final (_, _, value) in series) {
      most = math.max(most, value(week));
    }
  }
  final step = most <= 6 ? 1 : (most / 5).ceil();
  final top = (most / step).ceil() * step;
  return pw.SizedBox(
    height: 170,
    child: pw.Chart(
      grid: pw.CartesianGrid(
        xAxis: pw.FixedAxis.fromStrings(
          [for (final w in weeks) DateFormat.Md(locale).format(w.week)],
          marginStart: 24,
          marginEnd: 24,
          ticks: true,
        ),
        yAxis: pw.FixedAxis([
          for (var v = 0; v <= top; v += step) v,
        ], divisions: true),
      ),
      datasets: [
        for (final (label, color, value) in series)
          pw.LineDataSet(
            legend: label.tr(),
            color: color,
            drawSurface: false,
            drawPoints: true,
            pointSize: 3,
            lineWidth: 2,
            data: [
              for (final (index, week) in weeks.indexed)
                pw.PointChartValue(index.toDouble(), value(week).toDouble()),
            ],
          ),
      ],
      overlay: pw.ChartLegend(
        position: pw.Alignment.topLeft,
        textStyle: const pw.TextStyle(fontSize: 8),
        decoration: const pw.BoxDecoration(color: PdfColors.white),
      ),
    ),
  );
}

/// Les notes des thérapeutes de la semaine.
pw.Widget _notes(ReportExtras extras, DateFormat dateFormat) {
  if (extras.therapistNotes.isEmpty) {
    return pw.Text('progress.pdfNoNotes'.tr());
  }
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      for (final note in extras.therapistNotes)
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 8),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '${note.authorName} · ${dateFormat.format(note.date)}',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(note.text, style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
    ],
  );
}

/// Section « Compter » : parties de la semaine, nombres maîtrisés, en
/// cours et à retravailler.
pw.Widget _counting(List<Progress> week, ReportExtras extras) {
  final games = week.where((p) => p.isCounting).length;
  final profile = extras.counting;
  String numbers(List<int> list) => list.isEmpty ? '-' : list.join(', ');
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        games == 0
            ? 'progress.pdfCountingNone'.tr()
            : 'progress.pdfCountingGames'.tr(args: ['$games']),
      ),
      if (profile != null && profile.streaks.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        pw.Text('progress.pdfMastered'.tr(args: [numbers(profile.mastered)])),
        pw.Text('progress.pdfLearning'.tr(args: [numbers(profile.learning)])),
        pw.Text('progress.pdfToRework'.tr(args: [numbers(profile.toRework)])),
      ],
    ],
  );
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
  Future<ReportExtras> Function()? loadExtras,
}) async {
  final locale = context.locale.toString();
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await buildProgressPdf(
      childName: childName,
      all: all,
      week: week,
      locale: locale,
      extras: await loadExtras?.call() ?? const ReportExtras(),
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
