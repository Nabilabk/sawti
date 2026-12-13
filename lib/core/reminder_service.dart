import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/models/agenda_event.dart';
import '../data/models/child.dart';
import '../data/models/routine.dart';

/// Rappels de routine : une notification douce au parent, chaque jour à
/// l'heure choisie (« C'est l'heure de la routine du matin »). Rappels de
/// l'agenda : la veille de chaque événement, à 18 h.
///
/// Le `payload` dit à quoi sert chaque notification : `{enfant}/{routine}`
/// pour une routine, `event:{enfant}/{événement}` pour l'agenda.
///
/// Seulement sur Android et iOS ; ailleurs (web, tests), sans effet.
class ReminderService {
  ReminderService._();

  static final ReminderService instance = ReminderService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Vrai sur l'app Android ou iPhone. Dans un navigateur ou sur
  /// ordinateur, aucune notification n'est envoyée.
  static bool get isSupported => _supported;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// À appeler une fois dans `main.dart`.
  Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      tz_data.initializeTimeZones();
      try {
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (error) {
        debugPrint('Fuseau horaire inconnu, UTC utilisé : $error');
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          // Petite icône blanche du logo (res/drawable-*/ic_stat_logo.png).
          android: AndroidInitializationSettings('ic_stat_logo'),
          // La permission est demandée quand le parent choisit une heure.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (error) {
      debugPrint('Rappels indisponibles : $error');
    }
  }

  /// Demande au parent l'autorisation d'afficher des notifications
  /// (Android 13 et plus, iOS). Renvoie `true` si c'est accepté.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, badge: true) ?? false;
  }

  /// Met les rappels de [child] en accord avec ses [routines] : planifie
  /// ceux qui ont une heure, annule les autres (routine modifiée, heure
  /// retirée ou routine supprimée).
  Future<void> syncChild(Child child, List<Routine> routines) async {
    if (!_ready) return;
    try {
      final wanted = {
        for (final routine in routines)
          if (parseTime(routine.reminder) != null) routine.id: routine,
      };
      for (final request in await _plugin.pendingNotificationRequests()) {
        final payload = request.payload ?? '';
        if (!payload.startsWith('${child.id}/')) continue;
        final routineId = payload.substring(child.id.length + 1);
        if (!wanted.containsKey(routineId)) {
          await _plugin.cancel(id: request.id);
        }
      }
      for (final routine in wanted.values) {
        await _schedule(child, routine);
      }
    } catch (error) {
      debugPrint('Rappels de ${child.firstName} non planifiés : $error');
    }
  }

  /// Annule les rappels des enfants qui ne sont plus dans [childIds]
  /// (enfant supprimé).
  Future<void> keepOnlyChildren(Set<String> childIds) async {
    if (!_ready) return;
    for (final request in await _plugin.pendingNotificationRequests()) {
      var payload = request.payload ?? '';
      for (final prefix in [_eventPrefix, _summaryPrefix]) {
        if (payload.startsWith(prefix)) {
          payload = payload.substring(prefix.length);
        }
      }
      final childId = payload.split('/').first;
      if (!childIds.contains(childId)) await _plugin.cancel(id: request.id);
    }
  }

  static const String _eventPrefix = 'event:';
  static const String _summaryPrefix = 'summary:';

  /// Heure de la notification « Résumé de la semaine », le lundi.
  static const ({int hour, int minute}) summaryTime = (hour: 9, minute: 0);

  /// Chaque lundi matin, une notification douce : le résumé de la semaine
  /// de [child] est prêt (il est calculé à l'ouverture de l'espace
  /// parent). Planifiée une fois, elle se répète toutes les semaines.
  Future<void> scheduleWeeklySummary(Child child) async {
    if (!_ready) return;
    try {
      await _plugin.zonedSchedule(
        id: notificationId(child.id, _summaryPrefix),
        scheduledDate: nextWeekday(
          tz.TZDateTime.now(tz.local),
          DateTime.monday,
          summaryTime,
        ),
        title: 'summary.notification.title'.tr(),
        body: 'summary.notification.body'.tr(args: [child.firstName]),
        payload: '$_summaryPrefix${child.id}',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'week_summary',
            'summary.notification.channel'.tr(),
            channelDescription: 'summary.notification.channel_description'.tr(),
            playSound: false,
          ),
          iOS: const DarwinNotificationDetails(presentSound: false),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } catch (error) {
      debugPrint('Résumé de ${child.firstName} non planifié : $error');
    }
  }

  /// Prévient le parent, sans bruit, que [child] vient de gagner des
  /// badges. C'est une notification **de cet appareil** : le téléphone d'un
  /// autre parent les montre en ouvrant l'espace parent (une notification à
  /// distance demande le forfait payant Blaze).
  Future<void> showBadges(Child child, List<String> names) async {
    if (!_ready || names.isEmpty) return;
    try {
      await _plugin.show(
        id: notificationId(child.id, 'badges'),
        title: 'album.parent_new'.tr(args: [child.firstName]),
        body: names.join(', '),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'badges',
            'album.channel'.tr(),
            channelDescription: 'album.channel_description'.tr(),
            playSound: false,
          ),
          iOS: const DarwinNotificationDetails(presentSound: false),
        ),
      );
    } catch (error) {
      debugPrint('Badges de ${child.firstName} non annoncés : $error');
    }
  }

  /// Le prochain [weekday] (`DateTime.monday`…) à [time], après [now].
  static tz.TZDateTime nextWeekday(
    tz.TZDateTime now,
    int weekday,
    ({int hour, int minute}) time,
  ) {
    var next = nextInstance(now, time);
    while (next.weekday != weekday) {
      next = tz.TZDateTime(
        next.location,
        next.year,
        next.month,
        next.day + 1,
        time.hour,
        time.minute,
      );
    }
    return next;
  }

  /// Met les rappels de l'agenda de [child] en accord avec [events] : un
  /// rappel la veille de chaque événement à venir, à 18 h ; les rappels
  /// d'événements supprimés ou passés sont annulés.
  Future<void> syncEvents(
    Child child,
    List<AgendaEvent> events, {
    DateTime? now,
  }) async {
    if (!_ready) return;
    try {
      final current = now ?? DateTime.now();
      final wanted = {
        for (final event in events)
          if (event.reminderAt.isAfter(current)) event.id: event,
      };
      final prefix = '$_eventPrefix${child.id}/';
      for (final request in await _plugin.pendingNotificationRequests()) {
        final payload = request.payload ?? '';
        if (!payload.startsWith(prefix)) continue;
        if (!wanted.containsKey(payload.substring(prefix.length))) {
          await _plugin.cancel(id: request.id);
        }
      }
      for (final event in wanted.values) {
        await _scheduleEvent(child, event);
      }
    } catch (error) {
      debugPrint('Rappels de l’agenda de ${child.firstName} : $error');
    }
  }

  Future<void> _scheduleEvent(Child child, AgendaEvent event) async {
    // Le titre dans la langue de l'enfant, celle de la famille.
    final title = event.title(child.language);
    await _plugin.zonedSchedule(
      id: notificationId(child.id, '$_eventPrefix${event.id}'),
      scheduledDate: tz.TZDateTime.from(event.reminderAt, tz.local),
      title: 'reminders.eventTitle'.tr(args: [title]),
      body: event.time.isEmpty
          ? 'reminders.eventBody'.tr(args: [child.firstName, title])
          : 'reminders.eventBodyTime'.tr(
              args: [child.firstName, title, event.time],
            ),
      payload: '$_eventPrefix${child.id}/${event.id}',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'agenda_reminders',
          'reminders.eventChannelName'.tr(),
          channelDescription: 'reminders.eventChannelDescription'.tr(),
          playSound: false,
        ),
        iOS: const DarwinNotificationDetails(presentSound: false),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  /// Annule tous les rappels (déconnexion du parent).
  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAll();
  }

  Future<void> _schedule(Child child, Routine routine) async {
    final time = parseTime(routine.reminder)!;
    await _plugin.zonedSchedule(
      id: notificationId(child.id, routine.id),
      scheduledDate: nextInstance(tz.TZDateTime.now(tz.local), time),
      title: 'reminders.title'.tr(),
      body: 'reminders.body'.tr(args: [routine.name, child.firstName]),
      payload: '${child.id}/${routine.id}',
      notificationDetails: NotificationDetails(
        // Notification douce : pas de son, importance normale.
        android: AndroidNotificationDetails(
          'routine_reminders',
          'reminders.channelName'.tr(),
          channelDescription: 'reminders.channelDescription'.tr(),
          playSound: false,
        ),
        iOS: const DarwinNotificationDetails(presentSound: false),
      ),
      // Heure approximative (quelques minutes) : pas besoin de la
      // permission « alarmes exactes ».
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Un numéro de notification stable pour une routine (FNV-1a 31 bits).
  static int notificationId(String childId, String routineId) {
    var hash = 0x811c9dc5;
    for (final unit in '$childId/$routineId'.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  /// `07:30` → (heure 7, minute 30) ; `null` si vide ou mal écrit.
  static ({int hour, int minute})? parseTime(String? value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value ?? '');
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return (hour: hour, minute: minute);
  }

  /// (7, 30) → `07:30`.
  static String formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// La prochaine fois où il sera [time] : aujourd'hui si ce n'est pas
  /// encore passé, sinon demain.
  static tz.TZDateTime nextInstance(
    tz.TZDateTime now,
    ({int hour, int minute}) time,
  ) {
    var next = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!next.isAfter(now)) {
      next = tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + 1,
        time.hour,
        time.minute,
      );
    }
    return next;
  }
}
