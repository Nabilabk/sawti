import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/agenda_event.dart';

/// Agenda de la semaine : modèle, jours et rappel de la veille.
void main() {
  final event = AgendaEvent(
    id: 'e1',
    day: DateTime(2026, 11, 26),
    time: '14:30',
    titleFr: 'Médecin',
    titleAr: '',
    pictogram: 'assets/pictograms/jai_mal.webp',
    storyId: 's1',
  );

  test('enregistré avec sa date et son heure, relu à l\'identique', () {
    final map = event.toMap();
    expect((map['date'] as Timestamp).toDate(), DateTime(2026, 11, 26, 14, 30));
    final back = AgendaEvent.fromMap('e1', map);
    expect(back.day, DateTime(2026, 11, 26));
    expect(back.time, '14:30');
    expect(back.storyId, 's1');
  });

  test('titre dans la langue demandée, sinon dans l\'autre', () {
    expect(event.title('fr'), 'Médecin');
    expect(event.title('ar'), 'Médecin');
  });

  test('rappel la veille à 18 h', () {
    expect(event.reminderAt, DateTime(2026, 11, 25, 18));
  });

  test('semaine du lundi au dimanche, événements du jour par heure', () {
    expect(mondayOf(DateTime(2026, 11, 29)), DateTime(2026, 11, 23));
    expect(mondayOf(DateTime(2026, 11, 23, 9)), DateTime(2026, 11, 23));
    final morning = event.copyWith(id: 'e2', time: '09:00');
    final allDay = event.copyWith(id: 'e3', time: '');
    final other = event.copyWith(id: 'e4', day: DateTime(2026, 11, 27));
    expect(
      eventsOn([
        event,
        other,
        morning,
        allDay,
      ], DateTime(2026, 11, 26)).map((e) => e.id),
      ['e3', 'e2', 'e1'],
    );
  });
}
