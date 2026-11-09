import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/invitation.dart';
import 'package:autism_app/data/repositories/therapist_repository.dart';

void main() {
  test('Le code a toujours 6 chiffres, même commençant par 0', () {
    final random = Random(1);
    for (var i = 0; i < 500; i++) {
      final code = Invitation.generateCode(random);
      expect(Invitation.isValidCode(code), isTrue, reason: code);
    }
    expect(Invitation.isValidCode('12345'), isFalse);
    expect(Invitation.isValidCode('1234567'), isFalse);
    expect(Invitation.isValidCode('12a456'), isFalse);
  });

  test('Une invitation est valable 48 h', () {
    expect(Invitation.validity, const Duration(hours: 48));
    Invitation at(DateTime expiresAt) => Invitation(
      code: '042917',
      parentId: 'p',
      childId: 'c',
      childName: 'Lina',
      expiresAt: expiresAt,
    );
    expect(at(DateTime.now().add(const Duration(hours: 1))).isExpired, isFalse);
    expect(
      at(DateTime.now().subtract(const Duration(minutes: 1))).isExpired,
      isTrue,
    );
  });

  test('Invitation : relue depuis Firestore', () {
    final expiresAt = DateTime(2026, 11, 15, 10);
    final invitation = Invitation.fromMap('042917', {
      'parentId': 'p',
      'childId': 'c',
      'childName': 'Lina',
      'expiresAt': Timestamp.fromDate(expiresAt),
    });
    expect(invitation.code, '042917');
    expect(invitation.childName, 'Lina');
    expect(invitation.expiresAt, expiresAt);
  });

  test('Chaque erreur de code a son message traduit', () {
    for (final reason in [
      'invalidCode',
      'notFound',
      'expired',
      'network',
      'denied',
    ]) {
      expect(InvitationException(reason).messageKey, 'therapist.error.$reason');
    }
  });
}
