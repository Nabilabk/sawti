import 'package:cloud_firestore/cloud_firestore.dart';

/// Rôle de l'auteur d'une note (valeurs exactes du plan).
const String noteRoleParent = 'parent';
const String noteRoleTherapist = 'therapeute';

/// Une note de séance, écrite par le parent ou un thérapeute. Stockée
/// dans Firestore sous
/// `parents/{parentId}/children/{childId}/notes/{id}`.
///
/// Une réponse est une note comme les autres, avec [replyTo] (champ
/// `reponseA`) : chacun ne modifie que ses propres notes.
class Note {
  const Note({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.role,
    required this.text,
    required this.date,
    this.replyTo = '',
    this.editedAt,
    this.readBy = const [],
  });

  final String id;

  /// Uid de l'auteur (champ `auteurId`).
  final String authorId;

  /// Nom affiché de l'auteur au moment de l'écriture (champ `auteurNom`) :
  /// le thérapeute ne peut pas lire le profil du parent, et inversement.
  final String authorName;

  /// [noteRoleParent] ou [noteRoleTherapist].
  final String role;
  final String text;
  final DateTime date;

  /// Id de la note à laquelle celle-ci répond, ou vide.
  final String replyTo;

  /// Date de la dernière modification, ou `null`.
  final DateTime? editedAt;

  /// Uid de ceux qui ont lu la note (champ `luPar`). L'auteur y est dès
  /// l'écriture.
  final List<String> readBy;

  bool get isReply => replyTo.isNotEmpty;
  bool get byTherapist => role == noteRoleTherapist;

  /// Vrai si [uid] doit voir la pastille « nouvelle note ».
  bool isUnreadFor(String uid) => authorId != uid && !readBy.contains(uid);

  Note copyWith({String? text, DateTime? editedAt, List<String>? readBy}) {
    return Note(
      id: id,
      authorId: authorId,
      authorName: authorName,
      role: role,
      text: text ?? this.text,
      date: date,
      replyTo: replyTo,
      editedAt: editedAt ?? this.editedAt,
      readBy: readBy ?? this.readBy,
    );
  }

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'auteurId': authorId,
      'auteurNom': authorName,
      'role': role,
      'texte': text,
      'date': Timestamp.fromDate(date),
      if (replyTo.isNotEmpty) 'reponseA': replyTo,
      if (editedAt != null) 'modifieLe': Timestamp.fromDate(editedAt!),
      'luPar': readBy,
    };
  }

  factory Note.fromMap(String id, Map<String, dynamic> map) {
    final readBy = map['luPar'] as List<dynamic>? ?? const [];
    return Note(
      id: id,
      authorId: map['auteurId'] as String? ?? '',
      authorName: map['auteurNom'] as String? ?? '',
      role: map['role'] as String? ?? noteRoleParent,
      text: map['texte'] as String? ?? '',
      date: _date(map['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      replyTo: map['reponseA'] as String? ?? '',
      editedAt: _date(map['modifieLe']),
      readBy: readBy.whereType<String>().toList(),
    );
  }

  static DateTime? _date(Object? value) => value is Timestamp
      ? value.toDate()
      : value is DateTime
      ? value
      : null;
}

/// Une note et ses réponses (de la plus ancienne à la plus récente).
typedef NoteThread = ({Note note, List<Note> replies});

/// Range [notes] en fils : chaque note principale suivie de ses réponses.
/// Les fils sont du plus récent au plus ancien (selon la dernière
/// activité). Une réponse dont la note a été supprimée devient un fil.
List<NoteThread> groupNoteThreads(List<Note> notes) {
  final ids = {for (final note in notes) note.id};
  final replies = <String, List<Note>>{};
  final roots = <Note>[];
  for (final note in notes) {
    if (note.isReply && ids.contains(note.replyTo)) {
      replies.putIfAbsent(note.replyTo, () => []).add(note);
    } else {
      roots.add(note);
    }
  }
  final threads = [
    for (final root in roots)
      (
        note: root,
        replies: [...?replies[root.id]]
          ..sort((a, b) => a.date.compareTo(b.date)),
      ),
  ];
  DateTime lastActivity(NoteThread thread) =>
      thread.replies.isEmpty ? thread.note.date : thread.replies.last.date;
  threads.sort((a, b) => lastActivity(b).compareTo(lastActivity(a)));
  return threads;
}
