import 'package:autism_app/features/rewards/rewards_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';
import 'package:autism_app/data/seed/stickers.dart';

void main() {
  const service = RewardsService();

  test('aucun autocollant sous 5 étoiles', () {
    expect(service.unlocked(4), isEmpty);
  });

  test('un autocollant à 5 étoiles, deux à 10', () {
    expect(service.unlocked(5).map((s) => s.id), ['etoile']);
    expect(service.unlocked(10).length, 2);
  });

  test('jamais plus de 10 autocollants', () {
    expect(service.unlocked(500).length, 10);
    expect(service.next(500), isNull);
  });

  test('prochain autocollant et étoiles manquantes', () {
    expect(service.next(7)!.id, 'soleil');
    expect(service.starsToNext(7), 3);
  });

  test('autocollants gagnés entre deux totaux', () {
    final won = service.newlyUnlocked(before: 3, after: 11);
    expect(won.map((s) => s.id), ['etoile', 'soleil']);
  });
    test('chaque autocollant a son image', () {
    for (final sticker in stickers) {
      expect(
        File(sticker.image).existsSync(),
        isTrue,
        reason: 'Image manquante : ${sticker.image}',
      );
    }
  });
}