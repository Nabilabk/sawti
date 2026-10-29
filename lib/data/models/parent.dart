/// Un parent inscrit. Stocké dans Firestore sous `parents/{id}`,
/// où `id` est l'identifiant Firebase Authentication du parent.
class Parent {
  const Parent({
    required this.id,
    required this.name,
    required this.email,
  });

  final String id;
  final String name;
  final String email;

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
    };
  }

  factory Parent.fromMap(String id, Map<String, dynamic> map) {
    return Parent(
      id: id,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
    );
  }
}
