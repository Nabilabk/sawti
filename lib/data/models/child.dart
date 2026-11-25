import 'counting_profile.dart';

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
    this.gameLevels = const {},
    this.avatar = '',
    this.favoriteColor = '',
    this.counting = const CountingProfile(),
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

  /// Plus haut niveau débloqué dans chaque jeu (id du jeu → 1 à 3), champ
  /// `niveauxJeux`. Gardé dans Firestore pour ne pas être perdu quand
  /// l'app est réinstallée ou ouverte sur un autre appareil.
  final Map<String, int> gameLevels;

  /// Avatar choisi (id de `avatarIds`, par exemple `chat`), ou vide.
  /// Champ `profil.avatar`.
  final String avatar;

  /// Couleur préférée (clé de `favoriteColors`, par exemple `vert`), ou
  /// vide. Champ `profil.couleurPreferee`.
  final String favoriteColor;

  /// Réglages et progrès de l'espace « Compter » (champ `compter`).
  final CountingProfile counting;

  Child copyWith({
    String? firstName,
    int? age,
    String? language,
    String? photo,
    List<String>? therapists,
    Map<String, int>? gameLevels,
    String? avatar,
    String? favoriteColor,
    CountingProfile? counting,
  }) {
    return Child(
      id: id,
      firstName: firstName ?? this.firstName,
      age: age ?? this.age,
      language: language ?? this.language,
      photo: photo ?? this.photo,
      therapists: therapists ?? this.therapists,
      parentId: parentId,
      gameLevels: gameLevels ?? this.gameLevels,
      avatar: avatar ?? this.avatar,
      favoriteColor: favoriteColor ?? this.favoriteColor,
      counting: counting ?? this.counting,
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
      'niveauxJeux': gameLevels,
      'profil': {'avatar': avatar, 'couleurPreferee': favoriteColor},
      'compter': counting.toMap(),
    };
  }

  factory Child.fromMap(
    String id,
    Map<String, dynamic> map, {
    String parentId = '',
  }) {
    final therapists = map['therapeutes'] as List<dynamic>? ?? const [];
    final levels = map['niveauxJeux'];
    final profil = map['profil'];
    return Child(
      id: id,
      firstName: map['firstName'] as String? ?? '',
      age: (map['age'] as num?)?.toInt() ?? 0,
      language: map['language'] as String? ?? 'fr',
      photo: map['photo'] as String? ?? '',
      therapists: therapists.whereType<String>().toList(),
      parentId: parentId,
      gameLevels: {
        if (levels is Map)
          for (final entry in levels.entries)
            if (entry.key is String && entry.value is num)
              entry.key as String: (entry.value as num).toInt(),
      },
      avatar: profil is Map ? profil['avatar'] as String? ?? '' : '',
      favoriteColor: profil is Map
          ? profil['couleurPreferee'] as String? ?? ''
          : '',
      counting: CountingProfile.fromMap(map['compter']),
    );
  }
}
