import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:autism_app/core/reminder_service.dart';
import 'package:autism_app/data/models/routine.dart';

void main() {
  tz_data.initializeTimeZones();

  test("L'heure du rappel est lue et écrite en HH:mm", () {
    expect(ReminderService.parseTime('07:30'), (hour: 7, minute: 30));
    expect(ReminderService.parseTime('7:05'), (hour: 7, minute: 5));
    expect(ReminderService.parseTime('24:00'), isNull);
    expect(ReminderService.parseTime('12:60'), isNull);
    expect(ReminderService.parseTime(''), isNull);
    expect(ReminderService.parseTime(null), isNull);
    expect(ReminderService.formatTime(7, 5), '07:05');
  });

  group('Prochain rappel', () {
    final algiers = tz.getLocation('Africa/Algiers');

    test("aujourd'hui si l'heure n'est pas encore passée", () {
      final now = tz.TZDateTime(algiers, 2026, 11, 15, 6, 0);
      final next = ReminderService.nextInstance(now, (hour: 7, minute: 30));
      expect(next, tz.TZDateTime(algiers, 2026, 11, 15, 7, 30));
    });

    test('demain si elle est passée (même en fin de mois)', () {
      final now = tz.TZDateTime(algiers, 2026, 11, 30, 20, 0);
      final next = ReminderService.nextInstance(now, (hour: 7, minute: 30));
      expect(next, tz.TZDateTime(algiers, 2026, 12, 1, 7, 30));
    });

    test("demain aussi à l'heure pile", () {
      final now = tz.TZDateTime(algiers, 2026, 11, 15, 7, 30);
      final next = ReminderService.nextInstance(now, (hour: 7, minute: 30));
      expect(next.day, 16);
    });
  });

  test('Chaque routine a son numéro de notification, toujours le même', () {
    final a = ReminderService.notificationId('lina', 'matin');
    expect(ReminderService.notificationId('lina', 'matin'), a);
    expect(ReminderService.notificationId('lina', 'soir'), isNot(a));
    expect(ReminderService.notificationId('adam', 'matin'), isNot(a));
    expect(a, inInclusiveRange(0, 0x7fffffff));
  });

  test('Routine : champ rappel dans Firestore, absent si pas de rappel', () {
    const withReminder = Routine(
      id: 'r',
      name: 'Matin',
      moment: 'matin',
      steps: [],
      reminder: '07:30',
    );
    expect(withReminder.toMap()['rappel'], '07:30');
    expect(Routine.fromMap('r', withReminder.toMap()).reminder, '07:30');

    const without = Routine(id: 'r', name: 'Soir', moment: 'soir', steps: []);
    expect(without.toMap().containsKey('rappel'), isFalse);
    expect(Routine.fromMap('r', without.toMap()).reminder, isNull);
  });
}
