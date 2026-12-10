import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/visual_message.dart';
import 'package:autism_app/data/seed/quick_messages.dart';
import 'package:autism_app/features/messages/message_host.dart';

VisualMessage _message({String replyId = '', bool replySeen = false}) {
  return VisualMessage(
    id: 'm1',
    pictos: const [
      MessagePicto(
        id: 'manger',
        labelFr: 'manger',
        labelAr: 'أكل',
        image: 'assets/pictograms/manger.webp',
      ),
    ],
    textFr: "C'est l'heure de manger.",
    textAr: 'حان وقت الأكل.',
    authorId: 'parent1',
    authorName: 'Amel',
    role: 'parent',
    sentAt: DateTime(2026, 12, 8, 12, 30),
    voice: 'data:audio/mp4;base64,AAAA',
    read: true,
    readAt: DateTime(2026, 12, 8, 12, 31),
    replyId: replyId,
    repliedAt: replyId.isEmpty ? null : DateTime(2026, 12, 8, 12, 32),
    replySeen: replySeen,
  );
}

void main() {
  test('toMap / fromMap gardent tous les champs', () {
    final map = _message(replyId: 'oui').toMap();
    expect(map['date'], isA<Timestamp>());
    expect(map['lu'], isTrue);

    final back = VisualMessage.fromMap('m1', map);
    expect(back.pictos.single.labelAr, 'أكل');
    expect(back.text('ar'), 'حان وقت الأكل.');
    expect(back.sentAt, DateTime(2026, 12, 8, 12, 30));
    expect(back.readAt, DateTime(2026, 12, 8, 12, 31));
    expect(back.reply, MessageReply.yes);
    expect(back.repliedAt, DateTime(2026, 12, 8, 12, 32));
  });

  test('Le cache garde les dates, sans Timestamp ni voix', () {
    final map = _message(replyId: 'aide').toCache();
    expect(map.values.whereType<Timestamp>(), isEmpty);
    expect(map['voix'], '');

    final back = VisualMessage.fromMap('m1', map);
    expect(back.sentAt, DateTime(2026, 12, 8, 12, 30));
    expect(back.reply, MessageReply.help);
  });

  test('Une réponse est nouvelle tant que le parent ne l’a pas vue', () {
    expect(_message().hasNewReply, isFalse);
    expect(_message(replyId: 'oui').hasNewReply, isTrue);
    expect(_message(replyId: 'oui', replySeen: true).hasNewReply, isFalse);
  });

  test('Après 24 heures, un message n’est plus montré à l’enfant', () {
    final message = _message();
    expect(message.isFresh(DateTime(2026, 12, 9, 12)), isTrue);
    expect(message.isFresh(DateTime(2026, 12, 9, 13)), isFalse);
  });

  test('Une photo du parent n’est pas copiée dans le message', () {
    const photo = Pictogram(
      id: 'p1',
      labelFr: 'mamie',
      labelAr: 'جدتي',
      image: 'data:image/jpeg;base64,AAAA',
      category: 'famille',
    );
    expect(MessagePicto.of(photo).image, '');
  });

  test('Les 8 messages rapides ont leurs textes et toutes leurs images', () {
    expect(quickMessages, hasLength(8));
    for (final quick in quickMessages) {
      expect(quick.textFr, isNotEmpty);
      expect(quick.textAr, isNotEmpty);
      expect(
        quick.pictograms,
        hasLength(quick.pictogramIds.length),
        reason: quick.id,
      );
      expect(
        quick.pictograms.length,
        inInclusiveRange(1, VisualMessage.maxPictos),
      );
    }
  });

  test('Le message attend pendant le coin calme et l’espace parent', () {
    expect(MessageHost.canShowAt('/'), isTrue);
    expect(MessageHost.canShowAt('/communication'), isTrue);
    expect(MessageHost.canShowAt('/calm'), isFalse);
    expect(MessageHost.canShowAt('/parent/dashboard'), isFalse);
  });
}
