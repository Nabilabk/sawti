# Architecture de Sawti

Sawti est une application Flutter de communication par pictogrammes pour
les enfants autistes, avec un espace parent et un accès thérapeute.
Données dans Firebase (Authentication, Cloud Firestore), copie locale avec
Hive pour fonctionner sans Internet.

## 1. Les couches

```
lib/
├── app/          Routeur (go_router) et thème
├── core/         Services transverses et widgets partagés
├── data/         Modèles, dépôts (repositories), cache local, synchronisation
└── features/     Écrans, rangés par fonctionnalité
```

| Couche | Rôle | Exemples |
|---|---|---|
| **features/** | Écrans et widgets. Lisent l'état avec Riverpod (`ref.watch`) et appellent les dépôts. Aucun accès direct à Firestore. | `progress/progress_screen.dart`, `parent/therapists_screen.dart` |
| **data/repositories/** | Une classe par collection : lecture (flux) et écriture. Combinent Firestore, le cache Hive et la file de synchronisation. | `ChildRepository`, `ProgressRepository`, `TherapistRepository` |
| **data/local/**, **data/sync/** | Cache Hive (`LocalCache`) et écritures hors ligne (`SyncService`). | |
| **data/models/** | Classes simples avec `toMap()` / `fromMap()`. Les adaptateurs Hive sont dans `data/local/hive_adapters.dart`. | `Child`, `Routine`, `Progress`, `Invitation` |
| **core/** | Services sans écran : voix (TTS), rappels, suivi des erreurs, cache audio, traductions. | `reminder_service.dart`, `monitoring.dart` |

**État** : Riverpod 3. Chaque dépôt est exposé par un `Provider` qui
dépend de l'utilisateur connecté (`authStateProvider`). Les données sont
des `StreamProvider` (`childrenProvider`, `routinesProvider`,
`progressProvider`…) : l'écran se met à jour tout seul.

**Traductions** : `easy_localization`, un fichier JSON par module et par
langue dans `assets/translations/{fr,ar}/` (`common`, `auth`, `parent`,
`progress`, `therapist`, `reminders`…). Aucun texte en dur dans le code.

## 2. Modèle de données (Firestore)

```
parents/{parentId}                      nom, e-mail du parent
  └── children/{childId}                firstName, age, language, photo,
      │                                 therapeutes: [uid], invitation,
      │                                 profil { avatar, couleurPreferee }
      ├── pictograms/{pictoId}          labelFr, labelAr, image, category
      ├── routines/{routineId}          name, moment, steps[] (storyId),
      │                                 rappel ("07:30")
      ├── progress/{progressId}         type (routine|jeu|histoire|bonus),
      │                                 nom, score, etoiles, date, duree,
      │                                 niveau, trouves[], rates[]
      ├── stories/{storyId}             titreFr, titreAr, pages[], creeLe
      ├── moods/{AAAA-MM-JJ}            humeur, heure
      ├── notes/{noteId}                auteurId, auteurNom, role
      │                                 (parent|therapeute), texte, date,
      │                                 reponseA, modifieLe, luPar: [uid]
      ├── goals/{lundi AAAA-MM-JJ}      objectifs: [{ id, type, cible,
      │                                 nombre, fait, auteurId }]
      └── stats/{lundi AAAA-MM-JJ}      semaine, jours{0..6}, niveaux,
                                        emotions (agrégats, voir plus bas)
          stats/info                    version, reconstruitLe
therapists/{uid}                        nom, e-mail du thérapeute
invitations/{code}                      parentId, childId, childName,
                                        expiresAt (48 h), createdAt
```

- Les **photos** (pictogrammes du parent, photo de profil) sont rangées
  dans le document en `data:image/jpeg;base64,…`, réduites avant l'envoi.
  Firebase Storage demande le forfait payant Blaze.
- Les **ids** sont créés sur l'appareil (`collection.doc().id`) : un enfant,
  une routine ou un progrès peut être créé sans Internet.
- Les **progrès** sont enregistrés par `progressRepository.record(...)` en
  fin de jeu, de routine ou d'histoire (1 à 3 étoiles). Le même envoi met
  à jour l'agrégat de la semaine (`stats/{lundi}`), puis, en arrière-plan,
  les **objectifs** qui correspondent (`goals/{lundi}`, champ `fait`) :
  un objectif atteint ajoute une activité `bonus` de 3 étoiles.
- Les **notes de séance** : une réponse est une note avec `reponseA`
  (chacun ne modifie que ses notes). `luPar` contient ceux qui l'ont lue :
  la pastille « nouvelle note » compte les notes où l'on n'y est pas.
- Les **agrégats** `stats/{lundi}` : par jour (étoiles, routines,
  parties, histoires), par jeu et niveau (parties, total des scores), par
  émotion (trouvée / ratée). Les statistiques avancées lisent au plus 13
  documents au lieu de toutes les activités. `stats/info` dit qu'ils sont
  complets ; sinon (données d'avant la semaine 4, profil importé), le
  parent les recalcule une fois depuis `progress`.
- **Pagination** : notes et historique des activités par pages de 30
  (`limit(30)` + `startAfterDocument`), chargées au défilement.

## 3. Stratégie hors ligne

L'objectif : **en mode avion, tout reste utilisable et se synchronise au
retour d'Internet.**

### Lecture : « Hive d'abord, Firestore ensuite »

```
écran ──watch──▶ StreamProvider ──▶ repository.watchX()
                                       │
                 1. liste du cache Hive (affichée tout de suite)
                 2. chaque réponse de Firestore → affichée puis réécrite dans Hive
```

`cacheThenRemote()` (`data/local/local_cache.dart`) applique ce motif à
toutes les listes. Sans Internet, Firestore peut d'abord répondre une liste
vide depuis son propre cache : elle est ignorée si Hive connaît déjà des
données.

Boîtes Hive : `children` (clé = id du parent), `pictograms`, `routines`,
`progress`, `stories`, `notes` (clé = id de l'enfant), `goals` (clé =
`{id de l'enfant}|{lundi}`), `pending` (écritures en attente). Les
adaptateurs sont écrits à la main (pas de build_runner). Quand un
adaptateur change, on augmente `LocalCache.schemaVersion` : l'ancien cache
est effacé au démarrage et Firestore le remplit à nouveau. Les écritures
en attente sont gardées.

### Écriture : file `pending` et `SyncService`

```
repository.addX() ──▶ SyncService.write([WriteOp…])
                         1. range l'écriture dans Hive (drapeau aSynchroniser)
                         2. la donne à Firestore (l'écran est mis à jour tout de suite)
                         3. confirmation du serveur → retirée de la file
```

- L'écran **n'attend pas** le serveur : sans Internet, rien ne bloque.
- Au **retour d'Internet** (`connectivity_plus`) et au **démarrage**, tout
  ce qui attend est renvoyé, **dans l'ordre**.
- Toutes les écritures sont **rejouables** (créer/remplacer avec un id
  connu, modifier, supprimer). Les renvoyer deux fois donne le même
  résultat. Seule exception : `WriteOp.increment`, réservée aux agrégats
  `stats` (recalculables depuis les progrès).
- Une écriture refusée par les règles est abandonnée et signalée à
  Crashlytics.
- Le bandeau **« Hors ligne »** de l'espace parent affiche le nombre de
  changements en attente.

### Images et voix

- Images réseau (ARASAAC) : `cached_network_image` (cache disque).
- Voix enregistrées : `AudioCache` (`core/audio_cache.dart`) garde les
  fichiers sur l'appareil 60 jours.
- Polices du PDF : téléchargées une fois par `printing`.

### Déconnexion

À la déconnexion, le cache Hive (y compris les écritures en attente) et
les rappels programmés sont effacés : le parent suivant sur le même
appareil ne voit rien.

## 4. Règles de sécurité (`firestore.rules`)

| Qui | Peut faire |
|---|---|
| **Parent** | Tout sous `parents/{son uid}` : profil, enfants, pictogrammes, routines, progrès, histoires, humeurs, notes, objectifs, agrégats. |
| **Thérapeute** | Lire l'enfant dont le champ `therapeutes` contient son uid (avec son `profil`), et ses `progress`, `routines`, `pictograms`, `stories`, `moods`, `notes`, `goals`, `stats`. |
| **Thérapeute (notes)** | Créer une note signée de son uid avec `role: therapeute` ; modifier ou supprimer **seulement ses** notes ; sur les autres, seulement s'ajouter à `luPar`. Texte de 1 à 2000 caractères. |
| **Thérapeute (objectifs)** | Créer, modifier, supprimer `goals/{semaine}` (champs `objectifs` et `modifieLe` seulement, 20 objectifs au plus). |
| **Thérapeute, avec un code** | S'ajouter lui-même à `therapeutes` (seul changement accepté), si l'invitation existe, vise ce parent et cet enfant, et n'a pas expiré. |
| **Tout utilisateur connecté** | Lire un profil `therapists/{uid}` ; lire une invitation dont il connaît le code. |
| **Parent** | Créer une invitation pour un de ses enfants (code à 6 chiffres) ; supprimer ses invitations. |

- La liste des enfants du thérapeute utilise une requête **collection
  group** sur `children` (`therapeutes array-contains uid`). L'index est
  déclaré dans `firestore.indexes.json`, avec l'index composite
  `progress (type ↑, date ↓)` de l'historique filtré par type.
- Déploiement : `firebase deploy --only firestore` (règles + index).
- Le parent retire un accès en retirant l'uid de `therapeutes`.
- « Supprimer mon compte » redemande le mot de passe, puis supprime
  Firestore, Storage, et enfin le compte Authentication.

## 5. Services transverses

| Service | Fichier | Rôle |
|---|---|---|
| Rappels de routine | `core/reminder_service.dart`, `core/reminder_sync.dart` | Notification locale quotidienne à l'heure choisie (`flutter_local_notifications`, `timezone`). Replanifiée dès qu'une routine change. |
| Crashlytics / Analytics | `core/monitoring.dart` | Erreurs Flutter ; événements `routine_terminee`, `jeu_termine`, `picto_ajoute`. Coupés en debug et sur le web. |
| Export PDF | `features/progress/progress_pdf.dart`, `report_extras.dart` | Bilan de la semaine (`pdf`) : en-tête avec avatar, objectifs, humeurs, courbe sur 4 semaines, notes du thérapeute ; partagé par WhatsApp ou e-mail (`printing`). |
| Sauvegarde | `data/backup/child_backup.dart`, `features/parent/backup_actions.dart` | Export JSON d'un enfant (pictogrammes, routines, histoires, progrès) partagé avec `share_plus` ; import (`file_picker`) qui recrée l'enfant sur le compte connecté. |
| Voix | `core/tts_service.dart` | Synthèse vocale FR/AR (`flutter_tts`). |

## 6. Tests

`flutter test` : cache Hive (adaptateurs, cache puis Firestore), file de
synchronisation (ordre, renvoi, abandon), calculs des progrès, rendu de
l'écran Progrès en FR et AR, génération du PDF (simple et enrichi), codes
d'invitation, calcul des rappels, notes (fils, non lues), objectifs
(avancement, bonus une seule fois), agrégats hebdomadaires, rendu des
statistiques avancées en FR et AR, sauvegarde JSON et modèles de
routines.
