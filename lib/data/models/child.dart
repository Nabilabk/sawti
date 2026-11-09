/// Un enfant suivi par un parent. Stocké dans Firestore sous
/// `parents/{parentId}/children/{id}`.
class Child {
  const Child({
    required this.id,
    required this.firstName,
    required this.age,
    required this.language,
    this.photo = '',
    this.therapists = const [],
    this.parentId = '',
  });

  final String id;
  final String firstName;
  final int age;

  /// Langue de la voix : `fr` (français) ou `ar` (arabe).
  final String language;

  /// Photo de profil `data:image/jpeg;base64,...`, ou vide. Comme pour les
  /// pictogrammes, elle est dans le document (pas de Firebase Storage, qui
  /// demande le forfait payant Blaze).
  final String photo;

  /// Uid des thérapeutes qui ont accès à l'enfant (champ `therapeutes`).
  final List<String> therapists;

  /// Id du parent. Pas stocké dans le document (c'est le chemin) ; rempli
  /// pour les listes du thérapeute, qui voient des enfants de plusieurs
  /// parents.
  final String parentId;

  Child copyWith({
    String? firstName,
    int? age,
    String? language,
    String? photo,
    List<String>? therapists,
  }) {
    return Child(
      id: id,
      firstName: firstName ?? this.firstName,
      age: age ?? this.age,
      language: language ?? this.language,
      photo: photo ?? this.photo,
      therapists: therapists ?? this.therapists,
      parentId: parentId,
    );
  }

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'firstName': firstName,
      'age': age,
      'language': language,
      'photo': photo,
      'therapeutes': therapists,
    };
  }

  factory Child.fromMap(
    String id,
    Map<String, dynamic> map, {
    String parentId = '',
  }) {
    final therapists = map['therapeutes'] as List<dynamic>? ?? const [];
    return Child(
      id: id,
      firstName: map['firstName'] as String? ?? '',
      age: (map['age'] as num?)?.toInt() ?? 0,
      language: map['language'] as String? ?? 'fr',
      photo: map['photo'] as String? ?? '',
      therapists: therapists.whereType<String>().toList(),
      parentId: parentId,
    );
  }
}
