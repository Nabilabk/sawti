/// Un enfant suivi par un parent. Stocké dans Firestore sous
/// `parents/{parentId}/children/{id}`.
class Child {
  const Child({
    required this.id,
    required this.firstName,
    required this.age,
    required this.language,
  });

  final String id;
  final String firstName;
  final int age;

  /// Langue de la voix : `fr` (français) ou `ar` (arabe).
  final String language;

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'firstName': firstName,
      'age': age,
      'language': language,
    };
  }

  factory Child.fromMap(String id, Map<String, dynamic> map) {
    return Child(
      id: id,
      firstName: map['firstName'] as String? ?? '',
      age: (map['age'] as num?)?.toInt() ?? 0,
      language: map['language'] as String? ?? 'fr',
    );
  }
}
