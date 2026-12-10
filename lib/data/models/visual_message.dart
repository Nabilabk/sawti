import 'package:cloud_firestore/cloud_firestore.dart';

import 'pictogram.dart';

/// Un pictogramme d'un message : son mot et son image sont copiés dans le
/// message, pour l'afficher même si l'enfant n'a pas ce pictogramme.
class MessagePicto {
  const MessagePicto({
    required this.id,
    required this.labelFr,
    required this.labelAr,
    this.image = '',
  });

  /// Une photo (`data:`) n'est pas copiée : 4 photos dépasseraient la
  /// taille d'un document. Elle est retrouvée chez l'enfant avec [id].
  factory MessagePicto.of(Pictogram pictogram) => MessagePicto(
    id: pictogram.id,
    labelFr: pictogram.labelFr,
    labelAr: pictogram.labelAr,
    image: pictogram.image.startsWith('data:') ? '' : pictogram.image,
  );

  final String id;
  final String labelFr;
  final String labelAr;

  /// `assets/...` ou `https://...` ; vide pour une photo du parent.
  final String image;

  String label(String language) => language == 'ar' ? labelAr : labelFr;

  Map<String, dynamic> toMap() => {
    'id': id,
    'fr': labelFr,
    'ar': labelAr,
    'image': image,
  };

  factory MessagePicto.fromMap(Map<dynamic, dynamic> map) => MessagePicto(
    id: map['id'] as String? ?? '',
    labelFr: map['fr'] as String? ?? '',
    labelAr: map['ar'] as String? ?? '',
    image: map['image'] as String? ?? '',
  );
}

/// Les réponses possibles de l'enfant (champ `reponse`).
enum MessageReply {
  yes('oui', 'assets/pictograms/oui.webp'),
  no('non', 'assets/pictograms/non.webp'),
  ok('daccord', 'assets/pictograms/content.webp'),
  help('aide', 'assets/pictograms/aide.webp');

  const MessageReply(this.id, this.image);

  final String id;
  final String image;

  static MessageReply? fromId(String id) =>
      values.where((reply) => reply.id == id).firstOrNull;
}

/// Un message en images envoyé à l'enfant, dans
/// `parents/{parentId}/children/{childId}/messages/{id}`.
class VisualMessage {
  const VisualMessage({
    required this.id,
    required this.pictos,
    required this.textFr,
    required this.textAr,
    required this.authorId,
    required this.authorName,
    required this.role,
    required this.sentAt,
    this.voice = '',
    this.read = false,
    this.readAt,
    this.replyId = '',
    this.repliedAt,
    this.replySeen = false,
  });

  /// De 1 à 4 pictogrammes par message.
  static const int maxPictos = 4;

  /// Messages chargés au plus, les plus récents (historique et comptes).
  static const int historyLimit = 60;

  /// Longueur maximale du texte (aussi dans `firestore.rules`).
  static const int maxTextLength = 200;

  /// Un message plus ancien n'est plus montré à l'enfant : « C'est l'heure
  /// de manger » n'a plus de sens le lendemain. Le parent le voit toujours
  /// comme « pas lu » dans l'historique.
  static const Duration freshness = Duration(hours: 24);

  final String id;
  final List<MessagePicto> pictos;
  final String textFr;
  final String textAr;

  final String authorId;
  final String authorName;

  /// `parent` ou `therapeute` (comme les notes).
  final String role;
  final DateTime sentAt;

  /// Mot enregistré par l'auteur (`data:audio/...`), ou vide.
  final String voice;

  /// Montré à l'enfant, et quand (champs `lu`, `luLe`).
  final bool read;
  final DateTime? readAt;

  /// Réponse de l'enfant ([MessageReply.id]), vide sans réponse.
  final String replyId;
  final DateTime? repliedAt;

  /// Un parent a vu la réponse (pastille de l'espace parent).
  final bool replySeen;

  MessageReply? get reply => MessageReply.fromId(replyId);

  bool get hasNewReply => replyId.isNotEmpty && !replySeen;

  String text(String language) => language == 'ar' ? textAr : textFr;

  bool isFresh(DateTime now) => now.difference(sentAt) < freshness;

  Map<String, dynamic> toMap() => {
    'pictogrammes': [for (final picto in pictos) picto.toMap()],
    'texteFr': textFr,
    'texteAr': textAr,
    'auteurId': authorId,
    'auteurNom': authorName,
    'role': role,
    'date': Timestamp.fromDate(sentAt),
    'voix': voice,
    'lu': read,
    'luLe': _timestamp(readAt),
    'reponse': replyId,
    'reponduLe': _timestamp(repliedAt),
    'reponseVue': replySeen,
  };

  factory VisualMessage.fromMap(String id, Map<dynamic, dynamic> map) {
    final pictos = map['pictogrammes'];
    return VisualMessage(
      id: id,
      pictos: [
        if (pictos is List)
          for (final picto in pictos)
            if (picto is Map) MessagePicto.fromMap(picto),
      ],
      textFr: map['texteFr'] as String? ?? '',
      textAr: map['texteAr'] as String? ?? '',
      authorId: map['auteurId'] as String? ?? '',
      authorName: map['auteurNom'] as String? ?? '',
      role: map['role'] as String? ?? '',
      sentAt: _date(map['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      voice: map['voix'] as String? ?? '',
      read: map['lu'] as bool? ?? false,
      readAt: _date(map['luLe']),
      replyId: map['reponse'] as String? ?? '',
      repliedAt: _date(map['reponduLe']),
      replySeen: map['reponseVue'] as bool? ?? false,
    );
  }

  /// Copie pour le cache Hive, qui ne connaît pas `Timestamp` : les dates
  /// en millisecondes. La voix reste en ligne (trop lourde pour le cache).
  Map<String, dynamic> toCache() => {
    ...toMap(),
    'id': id,
    'voix': '',
    'date': sentAt.millisecondsSinceEpoch,
    'luLe': readAt?.millisecondsSinceEpoch,
    'reponduLe': repliedAt?.millisecondsSinceEpoch,
  };

  static Timestamp? _timestamp(DateTime? date) =>
      date == null ? null : Timestamp.fromDate(date);

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp() => value.toDate(),
    DateTime() => value,
    int() => DateTime.fromMillisecondsSinceEpoch(value),
    _ => null,
  };
}

/// Combien de messages ont été envoyés pendant une période, et combien ont
/// reçu une réponse de l'enfant.
class MessageCount {
  const MessageCount({this.sent = 0, this.replied = 0, this.complete = true});

  final int sent;
  final int replied;

  /// `false` si la liste s'arrête avant le début de la période : il y a eu
  /// au moins [sent] messages.
  final bool complete;

  /// Compte les [messages] (du plus récent au plus ancien, [limit] au plus
  /// sont chargés) envoyés de [from] inclus à [to] exclu.
  factory MessageCount.between(
    List<VisualMessage> messages,
    DateTime from,
    DateTime to, {
    required int limit,
  }) {
    final during = [
      for (final message in messages)
        if (!message.sentAt.isBefore(from) && message.sentAt.isBefore(to))
          message,
    ];
    return MessageCount(
      sent: during.length,
      replied: during.where((message) => message.reply != null).length,
      complete: messages.length < limit || messages.last.sentAt.isBefore(from),
    );
  }

  /// « 12 », ou « 60+ » quand le compte n'est pas complet.
  String get label => complete ? '$sent' : '$sent+';
}
