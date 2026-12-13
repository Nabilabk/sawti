/// Les noms des collections Firestore, à un seul endroit (les mêmes que
/// dans `firestore.rules`).
///
/// ```
/// parents/{parentId}/children/{childId}/{routines, pictograms, ...}
/// therapists/{uid}   invitations/{code}   templates/{id}
/// ```
abstract final class Collections {
  // Racine.
  static const String parents = 'parents';
  static const String therapists = 'therapists';
  static const String invitations = 'invitations';

  /// Bibliothèque de modèles partagés (publique).
  static const String templates = 'templates';

  // Sous `parents/{parentId}`.
  static const String children = 'children';

  // Sous `parents/{parentId}/children/{childId}`.
  static const String routines = 'routines';
  static const String pictograms = 'pictograms';
  static const String progress = 'progress';
  static const String stories = 'stories';
  static const String sentences = 'sentences';
  static const String moods = 'moods';
  static const String notes = 'notes';
  static const String goals = 'goals';
  static const String events = 'events';
  static const String stats = 'stats';
  static const String categories = 'categories';
  static const String choiceBoards = 'choiceBoards';
  static const String choices = 'choices';
  static const String alerts = 'alerts';
  static const String drawings = 'drawings';

  /// Fiche d'urgence de l'enfant (`urgence/fiche`) : jamais partagée.
  static const String emergency = 'urgence';

  /// Messages en images du parent vers l'enfant.
  static const String messages = 'messages';

  /// Badges gagnés (« Mon album »).
  static const String badges = 'badges';

  /// Petits réglages partagés de l'enfant (`settings/dessin` : idée du
  /// jour choisie par le parent).
  static const String settings = 'settings';

  /// Anciennes photos de profil de l'enfant.
  static const String avatarPhotos = 'avatar_photos';

  /// Toutes les collections d'un enfant, effacées avec lui ou avec le
  /// compte du parent. **Une nouvelle collection s'ajoute ici**, sinon ses
  /// données restent en ligne pour toujours.
  static const List<String> ofChild = [
    pictograms,
    routines,
    progress,
    stories,
    sentences,
    moods,
    notes,
    goals,
    events,
    stats,
    categories,
    choiceBoards,
    choices,
    alerts,
    drawings,
    messages,
    badges,
    settings,
    avatarPhotos,
    emergency,
    'usage', // Ancienne collection, encore chez certains enfants.
  ];

  /// `parents/{parentId}/children/{childId}`.
  static String childPath(String parentId, String childId) =>
      '$parents/$parentId/$children/$childId';
}
