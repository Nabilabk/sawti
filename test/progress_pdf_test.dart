import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/goal.dart';
import 'package:autism_app/data/models/mood.dart';
import 'package:autism_app/data/models/note.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/week_stats.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';
import 'package:autism_app/features/progress/progress_pdf.dart';
import 'package:autism_app/features/progress/report_extras.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('Le bilan de la semaine est généré en PDF', (tester) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('fr'), Locale('ar')],
        path: 'assets/translations',
        fallbackLocale: const Locale('fr'),
        startLocale: const Locale('fr'),
        saveLocale: false,
        assetLoader: const ModuleAssetLoader(),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    final week = weekStart(DateTime(2026, 11, 11));
    final activities = [
      Progress(
        id: '1',
        type: progressTypeGame,
        name: 'memoire',
        score: 7,
        stars: 2,
        date: DateTime(2026, 11, 10, 17),
      ),
      Progress(
        id: '2',
        type: progressTypeRoutine,
        name: 'Matin',
        score: 0,
        stars: 3,
        date: DateTime(2026, 11, 11, 8),
        durationSeconds: 600,
      ),
    ];

    final Uint8List? bytes = await tester.runAsync(
      () => buildProgressPdf(
        childName: 'Lina',
        all: activities,
        week: week,
        locale: 'fr',
        // Police intégrée : les tests n'ont pas accès à Google Fonts.
        theme: pw.ThemeData.base(),
      ),
    );

    expect(bytes, isNotNull);
    expect(bytes!.length, greaterThan(1000));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');

    // PDF enrichi : avatar, objectifs, humeurs, courbe et notes.
    final avatar = await tester.runAsync(
      () async =>
          webpToPng(await File('assets/avatars/chat.webp').readAsBytes()),
    );
    final extras = ReportExtras(
      avatar: avatar,
      goals: const [
        Goal(
          id: 'a',
          type: goalTypeRoutine,
          target: 'Matin',
          count: 3,
          done: 1,
        ),
        Goal(id: 'b', type: goalTypeGame, target: '', count: 2, done: 2),
      ],
      moods: [
        Mood(
          date: '2026-11-09',
          mood: moodContent,
          time: DateTime(2026, 11, 9),
        ),
        null,
        Mood(date: '2026-11-11', mood: moodPeur, time: DateTime(2026, 11, 11)),
        null,
        null,
        null,
        null,
      ],
      therapistNotes: [
        Note(
          id: 'n',
          authorId: 't',
          authorName: 'Dr Amel',
          role: noteRoleTherapist,
          text: 'Bonne seance, travailler la peur.',
          date: DateTime(2026, 11, 12, 10),
        ),
      ],
      trend: [
        for (final monday in lastFourWeeks(week))
          WeekStats.fromProgress(activities, monday),
      ],
    );
    final Uint8List? enriched = await tester.runAsync(
      () => buildProgressPdf(
        childName: 'Lina',
        all: activities,
        week: week,
        locale: 'fr',
        theme: pw.ThemeData.base(),
        extras: extras,
      ),
    );
    expect(ascii.decode(enriched!.sublist(0, 5)), '%PDF-');
    expect(enriched.length, greaterThan(bytes.length));
  });
}
