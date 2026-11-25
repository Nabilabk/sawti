import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../data/models/agenda_event.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/event_repository.dart';
import '../settings/settings_provider.dart';

/// « Ma semaine » : les 7 jours de la semaine en colonnes, aujourd'hui mis
/// en évidence, un pictogramme par événement. Un appui lit l'événement
/// (« Mardi, 14:30 : médecin ») puis ouvre l'histoire sociale liée.
class MyWeekScreen extends ConsumerWidget {
  const MyWeekScreen({super.key});

  /// Largeur minimale d'une colonne : en dessous, les jours défilent.
  static const double minColumnWidth = 92;

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    AgendaEvent event,
    String language,
  ) async {
    final day = DateFormat.EEEE(language).format(event.day);
    final text = event.time.isEmpty
        ? '$day : ${event.title(language)}'
        : '$day, ${event.time} : ${event.title(language)}';
    final tts = ref.read(ttsServiceProvider);
    await tts.speak(text, language);
    if (event.storyId.isEmpty || !context.mounted) return;
    await tts.waitUntilDone();
    if (context.mounted) {
      await context.push(AppRoutes.readStory(event.storyId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language =
        ref.watch(selectedChildProvider.select((c) => c?.language)) ??
        context.locale.languageCode;
    final events = ref.watch(eventsProvider).value ?? const <AgendaEvent>[];
    final now = DateTime.now();
    final monday = mondayOf(now);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
    final todayIndex = now.weekday - 1;
    final empty = days.every((day) => eventsOn(events, day).isEmpty);

    return Scaffold(
      appBar: AppBar(title: Text('agenda.myWeek'.tr())),
      body: SafeArea(
        child: Column(
          children: [
            if (empty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: Text(
                  'agenda.weekEmpty'.tr(),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = max(
                    (constraints.maxWidth - 16) / 7,
                    minColumnWidth,
                  );
                  final scrolls = width * 7 + 16 > constraints.maxWidth;
                  final row = Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < 7; i++)
                        SizedBox(
                          width: width,
                          child: _DayColumn(
                            day: days[i],
                            today: i == todayIndex,
                            language: language,
                            events: eventsOn(events, days[i]),
                            onTap: (event) =>
                                _open(context, ref, event, language),
                          ),
                        ),
                    ],
                  );
                  if (!scrolls) {
                    return Padding(
                      padding: const EdgeInsets.all(8),
                      child: row,
                    );
                  }
                  // Téléphone : les jours défilent, aujourd'hui visible.
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    controller: ScrollController(
                      initialScrollOffset: max(0, width * (todayIndex - 1)),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: row,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un jour : son nom, sa date, puis ses événements.
class _DayColumn extends ConsumerWidget {
  const _DayColumn({
    required this.day,
    required this.today,
    required this.language,
    required this.events,
    required this.onTap,
  });

  final DateTime day;
  final bool today;
  final String language;
  final List<AgendaEvent> events;
  final ValueChanged<AgendaEvent> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final settings = ref.watch(settingsProvider);
    final pictureSize = settings.tailleImages.pixels.clamp(56.0, 120.0);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: today
            ? primary.withValues(alpha: 0.14)
            : theme.colorScheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(
          color: today ? primary : Colors.transparent,
          width: 3,
        ),
      ),
      child: Column(
        children: [
          Text(
            DateFormat.E(language).format(day),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: today ? FontWeight.w800 : FontWeight.w600,
              color: today ? primary : null,
            ),
          ),
          Text(
            DateFormat.d(language).format(day),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: today ? primary : null,
            ),
          ),
          if (today)
            Text(
              'agenda.today'.tr(),
              style: theme.textTheme.labelMedium?.copyWith(color: primary),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                for (final event in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Semantics(
                      button: true,
                      label: event.title(language),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => onTap(event),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              SizedBox.square(
                                dimension: pictureSize,
                                child: event.pictogram.isEmpty
                                    ? Icon(
                                        Icons.event_rounded,
                                        size: pictureSize * 0.7,
                                        color: primary,
                                      )
                                    : PictogramImage(event.pictogram),
                              ),
                              if (event.time.isNotEmpty)
                                Text(
                                  event.time,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: AppTheme.text,
                                  ),
                                ),
                              if (event.storyId.isNotEmpty)
                                Icon(
                                  Icons.menu_book_rounded,
                                  size: 18,
                                  color: primary,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
