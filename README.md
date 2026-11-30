# Sawti

## Taille de l'app et démarrage (semaine 6)

### Ce qui a changé

- **Images en WebP** : les 95 images de `assets/` (pictogrammes, avatars,
  pièces d'avatar, autocollants) sont passées de PNG à WebP sans perte :
  **2 684 Ko → 830 Ko** (−69 %). Les chemins `.png` déjà enregistrés dans
  Firestore (pictogrammes de base copiés chez l'enfant, modèles partagés)
  sont redirigés vers le `.webp` par `assetImagePath`
  (`lib/core/pictogram_image.dart`). Le PDF convertit l'avatar en PNG.
- **Écrans lourds chargés à l'ouverture** (`deferred as` +
  `DeferredScreen`) : progrès (graphiques `fl_chart`), statistiques
  avancées, rapport PDF (`pdf`, `printing`), histoires (liste, lecture,
  gestion, éditeur). Sur le web, ce code est dans des fichiers à part ; sur
  Android, il n'est initialisé qu'à l'ouverture de l'écran.
- **Hive** : au démarrage, seules les boîtes de l'espace enfant sont
  ouvertes (`LocalCache.childBoxNames`) ; celles de l'espace parent
  (notes, objectifs, agenda, dessins) juste après le premier affichage
  (`LocalCache.openRemainingBoxes`).

### Mesurer

À faire sur une machine qui supporte la compilation (pas sur un PC de
8 Go) :

```sh
# Taille : un APK par architecture (arm64-v8a est celui des téléphones récents)
flutter build apk --release --split-per-abi
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk

# Démarrage : lancer en mode profile sur un téléphone, ouvrir Flutter
# DevTools > Performance, et noter le temps jusqu'à la première image.
flutter run --profile
```

| | Avant (commit `0a9f3ce`) | Après |
|---|---|---|
| Images de `assets/` | 2 684 Ko | 830 Ko |
| APK arm64-v8a (release) | à mesurer | à mesurer |
| Démarrage jusqu'à la 1re image (DevTools) | à mesurer | à mesurer |
