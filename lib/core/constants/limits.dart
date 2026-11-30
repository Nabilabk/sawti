/// Durées d'attente du réseau et tailles maximales, à un seul endroit.
abstract final class Timeouts {
  /// Lecture rapide avant de se rabattre sur le cache (objectifs).
  static const Duration quickRead = Duration(seconds: 4);

  /// Lecture de la fiche d'un enfant.
  static const Duration read = Duration(seconds: 5);

  /// Recherche ARASAAC, compte du parent.
  static const Duration request = Duration(seconds: 10);

  /// Écritures qui demandent Internet (partage, signalement, thérapeute).
  static const Duration write = Duration(seconds: 15);

  /// Sauvegarde ou restauration d'un enfant.
  static const Duration backup = Duration(seconds: 20);

  /// Recalcul des statistiques.
  static const Duration stats = Duration(seconds: 30);
}

/// Tailles maximales des images et des sons rangés dans les documents
/// Firestore (un document ne dépasse pas 1 Mo, et le texte base64 est un
/// tiers plus long que le fichier).
abstract final class SizeLimits {
  static const int kilobyte = 1024;

  /// Photo d'un pictogramme.
  static const int photoBytes = 700 * kilobyte;

  /// Photo et voix d'un pictogramme réunies, en caractères.
  static const int pictogramDocumentChars = 980 * kilobyte;

  /// Voix du parent (5 s en AAC : environ 30 Ko).
  static const int voiceBytes = 300 * kilobyte;

  /// Histoire entière (photos et voix comprises).
  static const int storyBytes = 900 * kilobyte;

  /// Dessin terminé (« J'ai fini »).
  static const int drawingBytes = 600 * kilobyte;
}
