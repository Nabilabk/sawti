import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Une invitation à suivre un enfant : pour un thérapeute, ou pour
/// l'autre parent ([forParent]). Stockée dans Firestore sous
/// `invitations/{code}` : le code à 6 chiffres est le nom du document.
class Invitation {
  const Invitation({
    required this.code,
    required this.parentId,
    required this.childId,
    required this.childName,
    required this.expiresAt,
    this.forParent = false,
  });

  /// Code pour l'autre parent (champ `role` = `parent`) : il aura les
  /// mêmes droits. Sinon, code pour un thérapeute (lecture, notes,
  /// objectifs). Les règles Firestore vérifient ce rôle.
  final bool forParent;

  /// Durée de validité d'un code.
  static const Duration validity = Duration(hours: 48);

  final String code;
  final String parentId;
  final String childId;

  /// Prénom de l'enfant, pour que le thérapeute sache qui il rejoint.
  final String childName;
  final DateTime expiresAt;

  bool get isExpired => !expiresAt.isAfter(DateTime.now());

  /// Un code au hasard de 6 chiffres, par exemple `042917`.
  static String generateCode([Random? random]) {
    final generator = random ?? Random.secure();
    return generator.nextInt(1000000).toString().padLeft(6, '0');
  }

  static bool isValidCode(String code) => RegExp(r'^\d{6}$').hasMatch(code);

  /// Le code n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'parentId': parentId,
      'childId': childId,
      'childName': childName,
      'expiresAt': Timestamp.fromDate(expiresAt),
      'createdAt': FieldValue.serverTimestamp(),
      'role': forParent ? 'parent' : 'therapeute',
    };
  }

  factory Invitation.fromMap(String code, Map<String, dynamic> map) {
    final expiresAt = map['expiresAt'];
    return Invitation(
      code: code,
      parentId: map['parentId'] as String? ?? '',
      childId: map['childId'] as String? ?? '',
      childName: map['childName'] as String? ?? '',
      expiresAt: expiresAt is Timestamp
          ? expiresAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
      forParent: map['role'] == 'parent',
    );
  }
}
