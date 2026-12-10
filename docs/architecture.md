# Architecture de Sawti

Sawti est une application Flutter de communication par pictogrammes pour
les enfants autistes, avec un espace parent et un accès thérapeute.
Données dans Firebase (Authentication, Cloud Firestore), copie locale avec
Hive pour fonctionner sans Internet.

## 1. Les couches

```
lib/
├── app/          Routeur (go_router) et thème
├── core/         Services transverses, widgets partagés et constantes
│   └── constants/  Noms des collections, délais réseau, tailles maximales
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
| **core/constants/** | Constantes partagées : `Collections` (noms des collections Firestore, `childPath`), `Timeouts` (délais réseau), `SizeLimits` (images et voix dans les documents). Les couleurs restent dans `app/theme.dart` et `app/parent_theme.dart`. | `collections.dart`, `limits.dart` |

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
      │                                 profil { avatar, couleurPreferee },
      │                                 parents: [uid] (co-parents),
      │                                 parentsNoms { uid: prénom },
      │                                 niveauxJeux { jeu: 1..3 },
      │                                 compter { objets, chiffres,
      │                                   series { "4": 3 } }
      ├── pictograms/{pictoId}          labelFr, labelAr, image, category
      ├── routines/{routineId}          name, moment, steps[] (storyId),
      │                                 rappel ("07:30")
      ├── progress/{progressId}         type (routine|jeu|compter|histoire|
      │                                 phrase|dessin|bonus),
      │                                 nom, score, etoiles, date, duree,
      │                                 niveau, trouves[], rates[]
      ├── stories/{storyId}             titreFr, titreAr, pages[], creeLe
      ├── moods/{AAAA-MM-JJ}            humeur, heure
      ├── events/{eventId}              date, heure, titreFr, titreAr,
      │                                 pictogramme, storyId (agenda)
      ├── notes/{noteId}                auteurId, auteurNom, role
      │                                 (parent|therapeute), texte, date,
      │                                 reponseA, modifieLe, luPar: [uid]
      ├── drawings/{drawingId}          image (data:image/png|jpeg), type
      │                                 (libre|coloriage|guide), page, creeLe,
      │                                 cadre, pictogrammes[], texteFr/Ar,
      │                                 favori, montre, reaction, reactionVoix,
      │                                 duree, couleurs, tampons
      ├── messages/{messageId}          pictogrammes[1..4] { id, fr, ar,
      │                                 image }, texteFr, texteAr, voix,
      │                                 auteurId, auteurNom, role, date,
      │                                 lu, luLe, reponse (oui|non|daccord|
      │                                 aide), reponduLe, reponseVue
      ├── badges/{badgeId}              obtenuLe (millisecondes), vuParent
      ├── settings/dessin               idee (pictogramme du jour, parent)
      ├── goals/{lundi AAAA-MM-JJ}      objectifs: [{ id, type, cible,
      │                                 nombre, fait, auteurId }]
      └── stats/{lundi AAAA-MM-JJ}      semaine, jours{0..6}, niveaux,
                                        emotions (agrégats, voir plus bas),
                                        cartes (cartes imprimées)
          stats/info                    version, reconstruitLe
therapists/{uid}                        nom, e-mail du thérapeute
invitations/{code}                      parentId, childId, childName,
                                        expiresAt (48 h), createdAt,
                                        role (therapeute|parent)
templates/{templateId}                  type (routine|histoire|phrase|dabord),
                                        titreFr, titreAr, contenu, auteurId,
                                        utilisations, signalements,
                                        signalePar: [uid], masque, creeLe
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
- **Compter** : les 3 jeux (`combien`, `montre_moi`, `panier`) enregistrent
  un progrès `type: compter` (aussi compté comme jeu : niveaux, scores,
  objectifs de type `compter`). Les nombres demandés vont dans
  `trouves`/`rates` (pas dans les émotions des agrégats), et
  `compter.series` garde, pour chaque nombre, les réussites du premier
  coup de suite : 3 = maîtrisé, 0 = à retravailler (il revient 3 fois plus
  souvent dans les jeux). « Remplis le panier » a 5 manches : son score est
  ramené sur 10 dans les progrès.
- **Co-parent** : la fiche reste sous le parent qui l'a créée ; l'autre
  parent est dans `parents`. `childrenProvider` donne ses enfants puis
  ceux partagés avec lui (requête collection group), et
  `dataOwnerIdProvider` fait lire et écrire toutes les données de l'enfant
  actif chez le créateur de la fiche. Un co-parent quitte la fiche, il ne
  la supprime pas.
- **Agenda** : `events` garde un mois d'historique ; « Ma semaine » montre
  du lundi au dimanche de la semaine en cours.
- **Bibliothèque de modèles** (`templates`, `TemplateRepository`,
  `features/library/`) : un parent partage une routine, une histoire, une
  phrase prête ou un tableau « D'abord / Ensuite ». Le modèle contient ses
  pictogrammes (mots, image, rôle) mais **jamais** de photo ni de voix :
  seules les images ARASAAC et `assets/` passent (`isShareableImage`), le
  reste est retiré et l'aperçu le dit. Aucun nom : seul `auteurId` est
  gardé. « Ajouter à mon enfant » copie le modèle et les pictogrammes qui
  manquent chez l'enfant (via `SyncService`), puis `utilisations + 1`.
  Trois signalements : `masque: true`. Liste paginée par 20, triée par
  `utilisations` ou `creeLe` (index composites).
- **Résumé de la semaine** (`WeekSummary`, `features/summary/`) : calculé
  sur l'appareil à partir des progrès, des humeurs et des objectifs, pour
  la dernière semaine terminée (il change chaque lundi), comparé à la
  semaine d'avant. Il compte aussi les messages en images (et les
  réponses), les badges gagnés et les cartes imprimées ; ces chiffres
  sont aussi dans les statistiques avancées (`ExtrasCard`). Seuls les 60
  derniers messages sont chargés : un compte coupé s'affiche « 60+ ».
  Les nombres maîtrisés n'ont pas d'historique : leur
  nombre est gardé chaque semaine dans les préférences de l'appareil.
- **Recherche** (`features/search/`) : dans les listes déjà en cache
  (pictogrammes, routines, histoires, phrases, agenda, notes), sans
  accents, majuscules ni voyelles courtes arabes (`normalizeForSearch`).
  Les 5 dernières recherches sont dans les préférences.
- **Dessins** (`DrawingRepository`, `features/drawing/`) : comme les
  photos, l'image est rangée dans le document (720 px au plus, PNG ou
  JPEG, 600 Ko au plus) au lieu de Firebase Storage. Les traits sont des
  listes de points (miroir possible), avec tampons et formes
  agrandissables et 3 feuilles ; le dessin pas fini est gardé dans les
  préférences de l'appareil (« Continue ton dessin »), comme le mode
  « Calme » (5 couleurs). Les 10 pages à colorier sont dessinées en code
  et remplies par zone (`floodFill`), avec un mode « Avec les numéros »
  (zones et légende par page). « Dessine avec moi » : 4 dessins en étapes,
  le tracé est validé s'il passe près de 70 % des points. « J'ai fini » :
  cadre, pictogrammes qui disent ce que montre le dessin (phrase lue),
  1 étoile (`type: dessin`) ; le parent répond par une réaction ou un mot
  enregistré, visibles sur le « frigo » de l'enfant.
- **Messages en images** (`MessageRepository`, `features/messages/`) : le
  parent ou le thérapeute envoie 1 à 4 pictogrammes, avec un mot
  enregistré s'il veut. L'appareil de l'enfant écoute les messages non
  lus en temps réel ; `MessageHost` les montre en grand par-dessus
  l'écran, sauf dans l'espace parent, le coin calme et la question de
  l'humeur (le message attend). Après 24 h, un message non lu n'est plus
  montré à l'enfant. Une photo du parent n'est pas copiée dans le message
  (taille du document) : elle est retrouvée chez l'enfant. Il n'y a pas de
  notification push (elles demandent un serveur) : l'app doit être
  ouverte du côté de l'enfant.
- **Cartes à imprimer** (`features/cards/`) : feuilles A4 de cartes à
  découper ou bandes de routine. `card_sheet.dart` calcule la mise en
  page sans Flutter, `cards_pdf.dart` la dessine. Après l'impression, le
  nombre de cartes s'ajoute à `stats/{lundi}.cartes` (gardé par
  `rebuild`, car il ne vient pas des activités).
- **Pictogrammes par la voix** (`voice_add_tab.dart`) : la phrase du
  parent est coupée en 10 mots au plus (`splitSpokenWords`), chaque mot
  est cherché dans la banque d'images et le parent valide avant l'ajout.
- **Album et badges** (`features/album/`) : `buildAlbum` fait la frise à
  partir de données déjà là (dessins, phrases, nombres, lettres,
  routines, badges), rien n'est enregistré en double. Les 15 badges sont
  dans `data/seed/badges.dart` et leurs règles dans `badge_rules.dart`
  (`computeBadges`, calculées depuis les progrès). `badges/{id}` garde un
  badge gagné même si ses activités sont effacées. `BadgeHost` le fête
  entre deux activités, jamais pendant. Le parent voit une carte sur son
  tableau de bord ; la notification n'est que sur l'appareil de l'enfant.
- **Suppression** : `Collections.ofChild` est la liste de toutes les
  collections d'un enfant. Elle sert à supprimer un enfant et à supprimer
  le compte. **Toute nouvelle collection doit y être ajoutée**, sinon ses
  données restent en ligne.
- **Export CSV** (`features/progress/csv_export.dart`) : date, type, nom,
  score, étoiles, filtrés par période et par type ; format Excel (BOM
  UTF-8, `;`) avec le paquet `csv`, partagé avec `share_plus`.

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
`progress`, `stories`, `sentences`, `choice_boards`, `categories`, `notes`,
`events`, `drawings` (clé = id de l'enfant ; seulement les 24 derniers
dessins), `messages` (sans la voix), `badges`, `goals` (clé = `{id de l'enfant}|{lundi}`), `pending` (écritures
en attente). Au démarrage, seules les boîtes de l'espace enfant sont
ouvertes (`LocalCache.childBoxNames`) ; les autres (`notes`, `goals`,
`events`, `drawings`, `messages`) juste après le premier affichage. Les humeurs
(`moods`) n'ont pas de boîte Hive : elles comptent sur le cache de
Firestore, et leurs écritures passent aussi par `SyncService`. Les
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
| **Parent** | Tout sous `parents/{son uid}` : profil, enfants, pictogrammes, routines, progrès, histoires, humeurs, notes, objectifs, agrégats, agenda. |
| **Co-parent** | L'enfant dont le champ `parents` contient son uid : lire et modifier la fiche (pas la supprimer), et lire/écrire toutes ses sous-collections. Il peut aussi inviter un thérapeute pour cet enfant. |
| **Co-parent, avec un code** | S'ajouter lui-même à `parents` (et son prénom dans `parentsNoms`), si l'invitation a `role: parent`, vise ce parent et cet enfant, et n'a pas expiré. |
| **Thérapeute** | Lire l'enfant dont le champ `therapeutes` contient son uid (avec son `profil`), et ses `progress`, `routines`, `pictograms`, `stories`, `moods`, `notes`, `goals`, `stats`, `events`, `drawings`, `messages`, `badges`. |
| **Thérapeute (notes)** | Créer une note signée de son uid avec `role: therapeute` ; modifier ou supprimer **seulement ses** notes ; sur les autres, seulement s'ajouter à `luPar`. Texte de 1 à 2000 caractères. |
| **Thérapeute (objectifs)** | Créer, modifier, supprimer `goals/{semaine}` (champs `objectifs` et `modifieLe` seulement, 20 objectifs au plus). |
| **Thérapeute (messages)** | Envoyer un message signé de son uid avec `role: therapeute` (1 à 4 pictogrammes, pas encore lu, sans réponse) ; supprimer **seulement les siens**. Il ne peut ni le marquer lu, ni répondre à la place de l'enfant. |
| **Thérapeute, avec un code** | S'ajouter lui-même à `therapeutes` (seul changement accepté), si l'invitation existe, n'est pas un code de parent, vise ce parent et cet enfant, et n'a pas expiré. |
| **Tout utilisateur connecté** | Lire un profil `therapists/{uid}` ; lire une invitation dont il connaît le code. |
| **Parent** | Créer une invitation pour un de ses enfants (code à 6 chiffres) ; supprimer ses invitations. |
| **Tout utilisateur connecté (bibliothèque)** | Lire `templates`. Créer un modèle signé de son uid (compteurs à zéro, `masque: false`) ; modifier le titre ou le contenu et supprimer **seulement les siens**. Sur les autres : seulement `utilisations + 1`, ou se signaler une fois (`signalePar`, `signalements + 1`, `masque` vrai au 3e). |

- Les listes des enfants du thérapeute et du co-parent utilisent une
  requête **collection group** sur `children` (`therapeutes` ou `parents`
  array-contains uid). Les index sont déclarés dans
  `firestore.indexes.json`, avec l'index composite `progress (type ↑,
  date ↓)` de l'historique filtré par type.
- Le rôle de l'invitation est vérifié des deux côtés : un code de
  thérapeute ne donne jamais les droits de parent, et inversement.
- Messages, badges et cartes imprimées n'ont pas besoin d'index
  composite. Le thérapeute ne lit pas `sentences`, `categories`,
  `choiceBoards`, `choices`, `alerts`, `settings` ni `avatar_photos`.
- Déploiement : `firebase deploy --only firestore` (règles + index).
- Le parent retire un accès en retirant l'uid de `therapeutes`.
- « Supprimer mon compte » redemande le mot de passe, puis supprime
  Firestore, Storage, et enfin le compte Authentication.

## 5. Services transverses

| Service | Fichier | Rôle |
|---|---|---|
| Rappels de routine et d'agenda | `core/reminder_service.dart`, `core/reminder_sync.dart` | Notification locale quotidienne à l'heure de la routine, et la veille à 18 h de chaque événement de l'agenda (`flutter_local_notifications`, `timezone`). Le `payload` (`{enfant}/{routine}` ou `event:{enfant}/{événement}`) sépare les deux. Replanifiées dès qu'une routine ou un événement change. |
| Code PIN parent | `features/parent/lock/pin_store.dart`, `parent_lock_dialog.dart` | Choisi une seule fois après la connexion ; empreinte SHA-256 salée dans `flutter_secure_storage` (un code par compte et par téléphone). L'app s'ouvre côté enfant ; le code n'est demandé que pour l'espace parent (après la session Firebase restaurée). Gardé après une déconnexion (le parent retrouve son code en se reconnectant) ; effacé avec le compte. « Code oublié » : mot de passe du compte, puis nouveau code. |
| Compter | `features/counting/` | Espace enfant « J'apprends à compter » : Découvrir (1 à 20) et 3 jeux sur le moteur commun (`games/game_screen.dart`, `finishGame`). Objets dessinés ou pictogramme choisi par le parent ; chiffres arabes orientaux en option. |
| Crashlytics / Analytics | `core/monitoring.dart` | Erreurs Flutter ; événements `routine_terminee`, `jeu_termine`, `picto_ajoute`. Coupés en debug et sur le web. |
| Export PDF | `features/progress/progress_pdf.dart`, `report_extras.dart` | Bilan de la semaine (`pdf`) : en-tête avec avatar, objectifs, humeurs, courbe sur 4 semaines, notes du thérapeute ; partagé par WhatsApp ou e-mail (`printing`). |
| Pages PDF communes | `core/pdf_kit.dart`, `core/widgets/pdf_preview_page.dart` | Aperçu, impression et partage des cartes et de l'album. Le texte est dessiné par Flutter puis placé en image (`pdfLabel`) : l'arabe est juste et aucune police n'est téléchargée. |
| Sauvegarde | `data/backup/child_backup.dart`, `features/parent/backup_actions.dart` | Export JSON d'un enfant (pictogrammes, routines, histoires, progrès) partagé avec `share_plus` ; import (`file_picker`) qui recrée l'enfant sur le compte connecté. |
| Voix | `core/tts_service.dart` | Synthèse vocale FR/AR (`flutter_tts`). |
| Résumé du lundi | `core/reminder_service.dart` (`scheduleWeeklySummary`) | Notification douce chaque lundi à 9 h, sans son (`payload` `summary:{enfant}`). |
| Écrans chargés à l'ouverture | `core/widgets/deferred_screen.dart` | `deferred as` pour les progrès (`fl_chart`), les statistiques avancées, le PDF et les histoires. |
| Images de l'app | `core/pictogram_image.dart` (`assetImagePath`) | Assets en WebP sans perte ; les anciens chemins `.png` enregistrés sont redirigés. |

## 6. Tests

`flutter test` : cache Hive (adaptateurs, cache puis Firestore), file de
synchronisation (ordre, renvoi, abandon), calculs des progrès, rendu de
l'écran Progrès en FR et AR, génération du PDF (simple et enrichi), codes
d'invitation, calcul des rappels, notes (fils, non lues), objectifs
(avancement, bonus une seule fois), agrégats hebdomadaires, rendu des
statistiques avancées en FR et AR, sauvegarde JSON et modèles de
routines, code PIN (redémarrage, ancien code repris), espace Compter
(séries, questions, rendu téléphone/tablette/arabe), co-parent et agenda
(modèles), modèles partagés (photos et voix retirées), résumé de la
semaine, recherche (accents, arabe), dessins (remplissage par zone),
export CSV et comparaison des semaines, messages en images, mise en page
des cartes, mots dictés, album et règles des badges.
