import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/mood.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/week_stats.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';
import 'package:autism_app/data/repositories/stats_repository.dart';
import 'package:autism_app/data/sync/sync_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:autism_app/features/parent/auth_service.dart';
import 'package:autism_app/features/progress/advanced_stats_screen.dart';

Progress _game(
  DateTime date, {
  String name = 'emotions',
  int level = 1,
  int score = 8,
  List<String> found = const [],
  List<String> missed = const [],
}) => Progress(
  id: '$date',
  type: progressTypeGame,
  name: name,
  score: score,
  stars: 2,
  date: date,
  level: level,
  found: found,
  missed: missed,
);

void main() {
  final monday = DateTime(2026, 11, 16);

  group('Agrégats stats/{semaine}', () {
    test('incrementTree imbrique les chemins et garde le texte', () {
      final tree = incrementTree({
        'semaine': '2026-11-16',
        'jours.2.etoiles': 3,
        'jours.2.parties': 1,
        'emotions.peur.rates': 1,
      });
      expect(tree['semaine'], '2026-11-16');
      final day = (tree['jours'] as Map)['2'] as Map;
      expect(day['etoiles'], isA<FieldValue>());
      expect(day.keys, ['etoiles', 'parties']);
      expect(
        ((tree['emotions'] as Map)['peur'] as Map)['rates'],
        isA<FieldValue>(),
      );
    });

    test("L'écriture increment se range dans Hive et se relit", () {
      const op = WriteOp.increment('parents/p/children/c/stats/2026-11-16', {
        'semaine': '2026-11-16',
        'jours.0.etoiles': 2,
      });
      final back = WriteOp.fromStorable(op.toStorable());
      expect(back.kind, 'increment');
      expect(back.data, op.data);
    });

    test('Le document de la semaine porte le nom du lundi', () {
      expect(
        StatsRepository.docPath('p', 'c', DateTime(2026, 11, 20)),
        'parents/p/children/c/stats/2026-11-16',
      );
    });
  });

  group('WeekStats', () {
    test('increments : chemins du document agrégé', () {
      final inc = WeekStats.increments(
        _game(
          DateTime(2026, 11, 18, 10),
          level: 2,
          score: 7,
          found: ['content', 'content'],
          missed: ['peur'],
        ),
        monday,
      );
      expect(inc, {
        'jours.2.etoiles': 2,
        'jours.2.parties': 1,
        'niveaux.emotions.2.parties': 1,
        'niveaux.emotions.2.score': 7,
        'emotions.content.trouves': 2,
        'emotions.peur.rates': 1,
      });
      // Hors de la semaine : rien.
      expect(
        WeekStats.increments(_game(DateTime(2026, 11, 23)), monday),
        isEmpty,
      );
    });

    test('fromProgress, toMap et fromMap donnent les mêmes chiffres', () {
      final all = [
        _game(DateTime(2026, 11, 16, 9), score: 10),
        _game(DateTime(2026, 11, 16, 10), score: 6),
        Progress(
          id: 'r',
          type: progressTypeRoutine,
          name: 'Matin',
          score: 0,
          stars: 3,
          date: DateTime(2026, 11, 17, 8),
        ),
        Progress(
          id: 'h',
          type: progressTypeStory,
          name: 'Chez le médecin',
          score: 0,
          stars: 1,
          date: DateTime(2026, 11, 22, 20),
        ),
      ];
      final week = WeekStats.fromProgress(all, monday);
      expect(week.starsPerDay, [4, 3, 0, 0, 0, 0, 1]);
      expect(week.routines, 1);
      expect(week.games, 2);
      expect(week.stories, 1);
      expect(week.levels['emotions']![1]!.rate, closeTo(0.8, 1e-9));

      final back = WeekStats.fromMap(monday, week.toMap());
      expect(back.starsPerDay, week.starsPerDay);
      expect(back.levels['emotions']![1]!.played, 2);
    });

    test('PeriodTotals classe les émotions de la mieux à la moins bien '
        'reconnue', () {
      final weeks = [
        WeekStats(
          week: monday,
          emotions: {
            'content': const EmotionStats(found: 4),
            'peur': const EmotionStats(found: 1, missed: 3),
          },
        ),
        WeekStats(
          week: DateTime(2026, 11, 9),
          emotions: {'triste': const EmotionStats(found: 1, missed: 1)},
        ),
      ];
      final order = [for (final e in PeriodTotals(weeks).emotionsByRate) e.key];
      expect(order, ['content', 'triste', 'peur']);
    });

    test('Les périodes donnent 1, 4 ou 13 lundis', () {
      expect(StatsPeriod.week.mondays(monday), [monday]);
      final month = StatsPeriod.month.mondays(monday);
      expect(month.length, 4);
      expect(month.first, DateTime(2026, 10, 26));
      expect(month.last, monday);
      expect(StatsPeriod.quarter.mondays(monday).length, 13);
    });

    test('moodsOfWeek place chaque humeur sur son jour', () {
      final moods = [
        Mood(
          date: '2026-11-18',
          mood: moodTriste,
          time: DateTime(2026, 11, 18),
        ),
      ];
      final week = moodsOfWeek(moods, monday);
      expect(week[2]?.mood, moodTriste);
      expect(week.where((m) => m != null).length, 1);
    });
  });

  group('Écran des statistiques avancées', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      EasyLocalization.logger.enableBuildModes = [];
      await EasyLocalization.ensureInitialized();
    });

    for (final (locale, title, periods) in [
      ('fr', 'Statistiques · Lina', ['3 mois', '1 semaine']),
      ('ar', 'الإحصائيات · Lina', ['3 أشهر', 'أسبوع']),
    ]) {
      testWidgets('s’affiche sur un petit téléphone ($locale)', (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final now = DateTime.now();
        final activities = [
          _game(now, found: ['content'], missed: ['peur']),
          _game(now.subtract(const Duration(days: 8)), name: 'tri', level: 2),
        ];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith((ref) => Stream.value(null)),
              statsReadyProvider.overrideWith(
                (ref, key) => Stream.value(false),
              ),
              childProgressProvider.overrideWith(
                (ref, key) => Stream.value(activities),
              ),
              childMoodsProvider.overrideWith(
                (ref, key) => Stream.value([
                  Mood(date: Mood.dateKey(now), mood: moodContent, time: now),
                ]),
              ),
            ],
            child: EasyLocalization(
              supportedLocales: const [Locale('fr'), Locale('ar')],
              path: 'assets/translations',
              fallbackLocale: const Locale('fr'),
              startLocale: Locale(locale),
              useOnlyLangCode: true,
              saveLocale: false,
              assetLoader: const ModuleAssetLoader(),
              child: Builder(
                builder: (context) => MaterialApp(
                  locale: context.locale,
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,
                  home: const AdvancedStatsScreen(
                    childKey: (parentId: 'p', childId: 'c'),
                    childName: 'Lina',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(title), findsOneWidget);
        expect(find.byType(TrendLineChart), findsOneWidget);
        expect(find.byType(MoodWeekCard), findsOneWidget);

        // Les autres périodes s'affichent sans erreur.
        for (final period in periods) {
          await tester.tap(find.text(period));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });
}
