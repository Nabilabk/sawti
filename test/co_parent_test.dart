import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/invitation.dart';

/// Deuxième parent : champ `parents` de l'enfant et rôle de l'invitation.
void main() {
  test('les co-parents sont gardés dans la fiche de l\'enfant', () {
    final child = Child.fromMap('c', {
      'firstName': 'Lina',
      'parents': ['p2'],
      'parentsNoms': {'p2': 'Karim'},
    }, parentId: 'p1');
    expect(child.parents, ['p2']);
    expect(child.parentNames, {'p2': 'Karim'});
    // p2 voit la fiche de p1 : il est co-parent, p1 non.
    expect(child.sharedWith('p2'), isTrue);
    expect(child.sharedWith('p1'), isFalse);

    final map = child.toMap();
    expect(map['parents'], ['p2']);
    expect(map['parentsNoms'], {'p2': 'Karim'});

    // Ancienne fiche : aucun co-parent.
    final old = Child.fromMap('c', {'firstName': 'Sami'});
    expect(old.parents, isEmpty);
    expect(old.sharedWith('p1'), isFalse);
  });

  test('un code de parent n\'est pas un code de thérapeute', () {
    final expires = DateTime(2026, 11, 27);
    final forParent = Invitation(
      code: '123456',
      parentId: 'p1',
      childId: 'c',
      childName: 'Lina',
      expiresAt: expires,
      forParent: true,
    );
    expect(forParent.toMap()['role'], 'parent');

    final therapist = Invitation.fromMap('654321', {
      'parentId': 'p1',
      'childId': 'c',
      'childName': 'Lina',
      'expiresAt': Timestamp.fromDate(expires),
    });
    // Les anciens codes (sans rôle) restent des codes de thérapeute.
    expect(therapist.forParent, isFalse);
    expect(
      Invitation.fromMap('123456', {
        ...forParent.toMap(),
        'expiresAt': Timestamp.fromDate(expires),
      }).forParent,
      isTrue,
    );
  });
}
