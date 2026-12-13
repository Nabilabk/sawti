/// Un badge de « Mon album » : une grande étape franchie par l'enfant.
/// Contrairement aux autocollants (gagnés avec les étoiles), chaque badge
/// récompense une chose précise.
class BadgeSeed {
  const BadgeSeed({
    required this.id,
    required this.image,
    required this.nameFr,
    required this.nameAr,
    required this.hintFr,
    required this.hintAr,
    required this.target,
  });

  final String id;

  /// Image de l'app (`assets/...`).
  final String image;
  final String nameFr;
  final String nameAr;

  /// Ce qu'il faut faire pour le gagner.
  final String hintFr;
  final String hintAr;

  /// Combien il en faut (50 phrases, 10 dessins…).
  final int target;

  String name(String language) => language == 'ar' ? nameAr : nameFr;
  String hint(String language) => language == 'ar' ? hintAr : hintFr;
}

/// Où en est l'enfant pour un badge.
class BadgeProgress {
  const BadgeProgress({
    required this.badge,
    required this.count,
    required this.target,
    this.earnedAt,
  });

  final BadgeSeed badge;

  /// Déjà fait, sans dépasser [target].
  final int count;

  /// Comme [BadgeSeed.target], sauf pour l'alphabet (26 ou 28 lettres).
  final int target;

  /// Quand le badge a été gagné, ou `null`.
  final DateTime? earnedAt;

  bool get earned => earnedAt != null;
}

/// Un badge gagné, dans
/// `parents/{parentId}/children/{childId}/badges/{id du badge}`.
///
/// Les règles sont calculées à partir des activités ; ce document garde le
/// badge même si une activité est supprimée, et dit si le parent l'a vu.
class ChildBadge {
  const ChildBadge({
    required this.id,
    required this.earnedAt,
    this.seenByParent = false,
  });

  final String id;
  final DateTime earnedAt;
  final bool seenByParent;

  /// Pour Firestore et pour le cache Hive (date en millisecondes).
  Map<String, dynamic> toMap() => {
    'obtenuLe': earnedAt.millisecondsSinceEpoch,
    'vuParent': seenByParent,
  };

  factory ChildBadge.fromMap(String id, Map<dynamic, dynamic> map) {
    final earned = map['obtenuLe'];
    return ChildBadge(
      id: id,
      earnedAt: DateTime.fromMillisecondsSinceEpoch(
        earned is num ? earned.toInt() : 0,
      ),
      seenByParent: map['vuParent'] as bool? ?? false,
    );
  }
}
