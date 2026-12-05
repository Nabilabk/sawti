import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/models/agenda_event.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/event_repository.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../settings/settings_provider.dart';
import '../../core/widgets/picto_label.dart';

/// « Ma semaine » : les 7 jours de la semaine en colonnes, aujourd'hui mis
/// en évidence, un pictogramme par événement. Un appui lit l'événement
/// (« Mardi, 14:30 : médecin ») puis ouvre l'histoire sociale liée.
///
/// Au style de la gare des nombres : un wagon par jour, et la mascotte dit
/// ce qui se passe aujourd'hui.
class MyWeekScreen extends ConsumerStatefulWidget {
  const MyWeekScreen({super.key});

  /// Largeur minimale d'une colonne : en dessous, les jours défilent.
  static const double minColumnWidth = 124;

  @override
  ConsumerState<MyWeekScreen> createState() => _MyWeekScreenState();
}

class _MyWeekScreenState extends ConsumerState<MyWeekScreen> {
  /// Téléphone : les jours défilent, aujourd'hui est visible au départ.
  final ScrollController _scroll = ScrollController(
    initialScrollOffset: max(
      0,
      (MyWeekScreen.minColumnWidth) * (DateTime.now().weekday - 2),
    ),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _open(AgendaEvent event, String language) async {
    final day = DateFormat.EEEE(language).format(event.day);
    final text = event.time.isEmpty
        ? '$day : ${event.title(language)}'
        : '$day, ${event.time} : ${event.title(language)}';
    final tts = ref.read(ttsServiceProvider);
    await tts.speak(text, language);
    if (event.storyId.isEmpty || !mounted) return;
    await tts.waitUntilDone();
    if (mounted) await context.push(AppRoutes.readStory(event.storyId));
  }

  @override
  Widget build(BuildContext context) {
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

    final todayEvents = eventsOn(events, days[todayIndex]);

    return TrainPage(
      title: 'agenda.myWeek'.tr(),
      bubble: todayEvents.isNotEmpty
          ? '${'agenda.today'.tr()} : '
                '${todayEvents.map((e) => e.title(language)).join(', ')}'
          : empty
          ? 'agenda.weekEmpty'.tr()
          : 'agenda.nothingToday'.tr(),
      bubbleHint: empty ? null : 'agenda.tapHint'.tr(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = max(
            (constraints.maxWidth - 16) / 7,
            MyWeekScreen.minColumnWidth,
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
                    index: i,
                    today: i == todayIndex,
                    past: i < todayIndex,
                    language: language,
                    events: eventsOn(events, days[i]),
                    onTap: (event) => _open(event, language),
                  ),
                ),
            ],
          );
          const padding = EdgeInsets.fromLTRB(8, 12, 8, 8);
          if (!scrolls) return Padding(padding: padding, child: row);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            controller: _scroll,
            padding: padding,
            child: row,
          );
        },
      ),
    );
  }
}

/// Un jour dans son wagon : son nom, sa date, puis ses événements.
class _DayColumn extends ConsumerWidget {
  const _DayColumn({
    required this.day,
    required this.index,
    required this.today,
    required this.past,
    required this.language,
    required this.events,
    required this.onTap,
  });

  final DateTime day;

  /// 0 = lundi : couleur du wagon.
  final int index;
  final bool today;

  /// Jour passé : plus clair.
  final bool past;
  final String language;
  final List<AgendaEvent> events;
  final ValueChanged<AgendaEvent> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final pictureSize = settings.tailleImages.pixels.clamp(56.0, 120.0);
    final (color, shadow) = TrainColors.wagons[index % 4];
    const wheel = DecoratedBox(
      decoration: BoxDecoration(
        color: TrainColors.wheel,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: 16),
    );

    Widget line(String text, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: style?.copyWith(
          fontWeight: FontWeight.w800,
          color: TrainColors.ink,
        ),
      ),
    );

    return Opacity(
      opacity: past ? 0.55 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(22),
                  border: today
                      ? Border.all(color: TrainColors.violet, width: 4)
                      : null,
                  boxShadow: [
                    BoxShadow(color: shadow, offset: const Offset(0, 4)),
                  ],
                ),
                child: Column(
                  children: [
                    line(
                      DateFormat.E(language).format(day),
                      theme.textTheme.titleMedium,
                    ),
                    line(
                      DateFormat.d(language).format(day),
                      theme.textTheme.headlineSmall,
                    ),
                    if (today)
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: TrainColors.violet,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'agenda.today'.tr(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListView(
                          // En bas : la place du nuage du coin calme.
                          padding: const EdgeInsets.fromLTRB(4, 6, 4, 72),
                          children: [
                            for (final event in events)
                              _EventCard(
                                event: event,
                                language: language,
                                pictureSize: pictureSize,
                                onTap: () => onTap(event),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 3),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [wheel, wheel],
            ),
          ],
        ),
      ),
    );
  }
}

/// Un événement : son image, son titre, son heure, et un livre s'il a une
/// histoire.
class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.language,
    required this.pictureSize,
    required this.onTap,
  });

  final AgendaEvent event;
  final String language;
  final double pictureSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label: event.title(language),
        child: PopOnTap(
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: pictureSize),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: event.pictogram.isEmpty
                            ? const Icon(
                                Icons.event_rounded,
                                size: 48,
                                color: TrainColors.violet,
                              )
                            : PictogramImage(event.pictogram),
                      ),
                    ),
                    ExcludeSemantics(
                      child: PictoLabel(
                        event.title(language),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontSize: 17,
                          color: TrainColors.ink,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (event.time.isNotEmpty)
                      Text(
                        event.time,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: TrainColors.violetDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    if (event.storyId.isNotEmpty)
                      const Icon(
                        Icons.menu_book_rounded,
                        size: 20,
                        color: TrainColors.violet,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
