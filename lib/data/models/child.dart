import 'counting_profile.dart';
import 'home_layout.dart';
import 'letters_profile.dart';
import 'setup_answers.dart';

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
    this.homeLayout = const HomeLayout(),
    this.counting = const CountingProfile(),
    this.letters = const LettersProfile(),
    this.parents = const [],
    this.parentNames = const {},
    this.setup,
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

  /// Cartes de l'accueil choisies par le parent : ordre, cartes masquées,
  /// cartes par ligne. Champ `profil.accueil`.
  final HomeLayout homeLayout;

  /// Réglages et progrès de l'espace « Compter » (champ `compter`).
  final CountingProfile counting;

  /// Progrès de l'espace « Lettres » (champ `lettres`).
  final LettersProfile letters;

  /// Uid des autres parents (co-parents) qui ont les mêmes droits que le
  /// parent qui a créé la fiche (champ `parents`). Ils rejoignent l'enfant
  /// avec un code ; chacun garde son propre code PIN sur son téléphone.
  final List<String> parents;

  /// Prénom de chaque co-parent, écrit par lui en rejoignant l'enfant
  /// (champ `parentsNoms`, uid → nom).
  final Map<String, String> parentNames;

  /// Réponses du questionnaire de configuration intelligente, ou `null`
  /// s'il n'a pas été rempli (champ `profil.questionnaire`).
  final SetupAnswers? setup;

  /// Vrai si la fiche a été créée par un autre parent que [uid] : [uid]
  /// est co-parent (il peut quitter la fiche, pas la supprimer).
  bool sharedWith(String uid) => parentId.isNotEmpty && parentId != uid;

  Child copyWith({
    String? firstName,
    int? age,
    String? language,
    String? photo,
    List<String>? therapists,
    Map<String, int>? gameLevels,
    String? avatar,
    String? favoriteColor,
    HomeLayout? homeLayout,
    CountingProfile? counting,
    LettersProfile? letters,
    List<String>? parents,
    Map<String, String>? parentNames,
    SetupAnswers? setup,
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
      homeLayout: homeLayout ?? this.homeLayout,
      counting: counting ?? this.counting,
      letters: letters ?? this.letters,
      parents: parents ?? this.parents,
      parentNames: parentNames ?? this.parentNames,
      setup: setup ?? this.setup,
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
      'profil': {
        'avatar': avatar,
        'couleurPreferee': favoriteColor,
        'accueil': homeLayout.toMap(),
        'questionnaire': ?setup?.toMap(),
      },
      'compter': counting.toMap(),
      'lettres': letters.toMap(),
      'parents': parents,
      'parentsNoms': parentNames,
    };
  }

  factory Child.fromMap(
    String id,
    Map<String, dynamic> map, {
    String parentId = '',
  }) {
    final therapists = map['therapeutes'] as List<dynamic>? ?? const [];
    final parents = map['parents'] as List<dynamic>? ?? const [];
    final names = map['parentsNoms'];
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
      homeLayout: HomeLayout.fromMap(profil is Map ? profil['accueil'] : null),
      setup: SetupAnswers.fromMap(
        profil is Map ? profil['questionnaire'] : null,
      ),
      counting: CountingProfile.fromMap(map['compter']),
      letters: LettersProfile.fromMap(map['lettres']),
      parents: parents.whereType<String>().toList(),
      parentNames: {
        if (names is Map)
          for (final MapEntry(:key, :value) in names.entries)
            if (key is String && value is String) key: value,
      },
    );
  }
}
