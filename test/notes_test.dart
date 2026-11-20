import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/note.dart';

Note _note(
  String id,
  DateTime date, {
  String author = 'parent1',
  String replyTo = '',
  List<String> readBy = const [],
}) {
  return Note(
    id: id,
    authorId: author,
    authorName: author,
    role: author.startsWith('t') ? noteRoleTherapist : noteRoleParent,
    text: 'Texte $id',
    date: date,
    replyTo: replyTo,
    readBy: readBy,
  );
}

void main() {
  test('toMap / fromMap gardent tous les champs', () {
    final note = Note(
      id: 'n1',
      authorId: 'therapist1',
      authorName: 'Dr Amel',
      role: noteRoleTherapist,
      text: 'Bonne séance',
      date: DateTime(2026, 11, 17, 10),
      replyTo: 'n0',
      editedAt: DateTime(2026, 11, 17, 11),
      readBy: const ['therapist1'],
    );
    final map = note.toMap();
    expect(map['auteurId'], 'therapist1');
    expect(map['role'], 'therapeute');
    expect(map['reponseA'], 'n0');
    expect(map['date'], isA<Timestamp>());

    final back = Note.fromMap('n1', map);
    expect(back.authorName, 'Dr Amel');
    expect(back.text, 'Bonne séance');
    expect(back.replyTo, 'n0');
    expect(back.editedAt, DateTime(2026, 11, 17, 11));
    expect(back.readBy, ['therapist1']);
    expect(back.byTherapist, isTrue);
  });

  test('Une note sans réponse n’écrit pas reponseA ni modifieLe', () {
    final map = _note('n1', DateTime(2026, 11, 17)).toMap();
    expect(map.containsKey('reponseA'), isFalse);
    expect(map.containsKey('modifieLe'), isFalse);
  });

  test('Non lue seulement pour les autres, tant que luPar ne les contient pas', () {
    final note = _note('n1', DateTime(2026, 11, 17), readBy: ['parent1']);
    expect(note.isUnreadFor('parent1'), isFalse); // l'auteur
    expect(note.isUnreadFor('therapist1'), isTrue);
    expect(
      note.copyWith(readBy: ['parent1', 'therapist1']).isUnreadFor('therapist1'),
      isFalse,
    );
  });

  test('Les réponses sont rangées sous leur note, le fil le plus actif en haut', () {
    final notes = [
      _note('a', DateTime(2026, 11, 16, 9)),
      _note('b', DateTime(2026, 11, 17, 9)),
      _note('a2', DateTime(2026, 11, 18, 12), author: 't1', replyTo: 'a'),
      _note('a1', DateTime(2026, 11, 18, 10), author: 't1', replyTo: 'a'),
      // Sa note a été supprimée : la réponse devient un fil.
      _note('x1', DateTime(2026, 11, 15), replyTo: 'supprimee'),
    ];
    final threads = groupNoteThreads(notes);
    expect([for (final t in threads) t.note.id], ['a', 'b', 'x1']);
    expect([for (final r in threads.first.replies) r.id], ['a1', 'a2']);
    expect(threads[1].replies, isEmpty);
  });
}
