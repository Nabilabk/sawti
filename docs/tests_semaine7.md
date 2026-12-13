# Tests de la semaine 7 (Maryam), pas à pas

À faire avant le gel du code (dimanche 13 décembre, 18 h).
Chaque test indique **Où** aller, les **Étapes** à suivre et le **Résultat attendu**. Cochez la case quand le résultat est bon. Sinon, notez ce qui se passe à la place (capture d'écran, langue, appareil).

---

## 0. Préparation (à faire une seule fois)

### 0.1 Lancer les tests automatiques

**Où** : un terminal PowerShell dans le dossier `C:\Users\DELL\sawti`.

**Étapes** : lancer ces commandes une par une.

```powershell
flutter analyze
```
```powershell
flutter test
```
```powershell
powershell -ExecutionPolicy Bypass -File tool/check_translations.ps1
```

**Résultat attendu**
- [ ] `flutter analyze` : aucune ligne `error` ni `warning`. Les lignes `info` « material.dart is deprecated » sont normales.
- [ ] `flutter test` : tout passe, sauf 2 tests de `test/widget_test.dart` (échec connu, il existait déjà).
- [ ] Traductions : les sections 1, 2 et 3 sont vides. Dans la section 4, seuls les deux textes bilingues de l'onboarding apparaissent (« Passer / ... » et « Suivant / ... »), et c'est normal.

### 0.2 Installer l'app sur un téléphone

**Étapes**
1. Branchez le téléphone Android en USB, avec le « Débogage USB » activé (Paramètres → Options pour les développeurs).
2. Lancez :
   ```powershell
   flutter run
   ```
3. Si une ancienne version de Sawti est installée, désinstallez-la d'abord. C'est nécessaire pour voir la nouvelle icône et le nouvel écran de démarrage.

- [ ] L'app s'ouvre sans erreur rouge dans le terminal.

### 0.3 Gestes à connaître (utilisés dans tous les tests)

| Je veux… | Comment faire |
|---|---|
| Entrer dans l'espace parent depuis l'espace enfant | Sur l'accueil de l'enfant, garder le doigt **3 secondes** sur le **cadenas**, puis taper le code parent à 4 chiffres. |
| Revenir à l'espace enfant | Espace parent → onglet **Compte** (en bas) → **Espace enfant**. |
| Ouvrir les réglages | Espace parent → **Compte** → **Réglages sensoriels**. |
| Passer l'espace parent en arabe | **Compte** → ligne **Langue** → **Arabe**. |
| Passer l'enfant en arabe | **Compte** → **⋮** à côté de l'enfant → **Modifier** → **Langue** → Arabe → Enregistrer. |
| Thème sombre | **Réglages sensoriels** → **Affichage** → **Thème** → **Toujours sombre**. |
| Couper les animations | **Réglages sensoriels** → désactiver **Animations**. |
| Texte à 150 % | **Réglages sensoriels** → **Lecture** → **Taille du texte** → 150 %. |
| Tester sans Internet | Activer le **mode avion** du téléphone. |
| Ouvrir le coin calme | Le **bouton flottant** du coin calme, présent sur tous les écrans de l'enfant. |

---

## 1. Questionnaire de réglage

Le questionnaire n'est **jamais imposé**. L'âge n'est plus demandé : il vient de la fiche de l'enfant.

### 1.1 Il ne s'ouvre pas pendant l'onboarding

**Où** : première ouverture de l'app, avec un compte neuf.

**Étapes**
1. Désinstallez l'app, réinstallez-la (`flutter run`), puis créez un **nouveau compte**.
2. Suivez l'onboarding jusqu'à la création de l'enfant (prénom, âge, avatar, couleur).
3. Validez.

**Résultat attendu**
- [ ] Le logo s'affiche sur la première page de l'onboarding.
- [ ] Après la création de l'enfant, on arrive **directement** sur l'accueil de l'enfant. Pas de questionnaire.

### 1.2 La carte « Régler l'app pour … » dans l'espace parent

**Où** : espace parent → onglet **Accueil**.

**Résultat attendu**
- [ ] En haut, une carte **« Régler l'app pour [prénom] en 5 questions »** avec **Commencer** et **Plus tard**.
- [ ] **Plus tard** cache la carte. Elle ne revient pas après avoir fermé et rouvert l'app.
- [ ] Pour un enfant qui a déjà rempli le questionnaire, la carte n'apparaît pas.

### 1.3 Les 5 questions

**Où** : touchez **Commencer** sur la carte de 1.2 (ou voir 1.6).

**Étapes**
1. Lisez chaque question, puis touchez une réponse.
2. Sur la question 3, touchez **Précédent** (bouton en bas de l'écran).
3. Sans toucher de réponse, touchez **Suivant** (en bas à droite).
4. Avancez jusqu'à la fin : sur la dernière question, le bouton devient **Voir le résumé**.

**Résultat attendu**
- [ ] **Aucune question sur l'âge.** Les 5 questions sont : parle, lit, bruits, images qui bougent, toucher l'écran.
- [ ] En haut, une barre de 5 segments et « 1/5 », « 2/5 »…
- [ ] Chaque question montre la photo ou l'avatar de l'enfant, la question avec son prénom, et une petite phrase « pourquoi on demande ».
- [ ] Les réponses sont de **grandes lignes** (image, texte, rond à cocher). La réponse touchée se coche un court instant, puis la question suivante arrive.
- [ ] **Précédent** revient à la question 2 avec la réponse déjà cochée. Il est grisé sur la question 1.
- [ ] **Suivant** passe à la question suivante en gardant la réponse cochée.
- [ ] En arabe, les flèches des boutons sont dans le bon sens.
- [ ] À la fin : **« Voici ce que nous avons réglé pour [prénom] »**, avec en dessous « Âge de la fiche : X ans ».
- [ ] Avec le texte agrandi à 150 % (réglages du téléphone), rien ne déborde.

### 1.4 Les règles automatiques

**Où** : refaites le questionnaire avec les réponses ci-dessous (voir 1.6), puis regardez l'écran récapitulatif. Pour changer d'âge, modifiez la fiche de l'enfant (**⋮** → **Modifier**).

| Fiche et réponses | Résultat attendu dans le récapitulatif |
|---|---|
| Enfant de **3 ans**, parle **Pas encore**, lit **Pas encore** | [ ] Cartes de l'accueil **Débutant**, **grandes images**, **pictogrammes seuls**, voix **lente** |
| Enfant de **9 ans**, parle **Oui, en phrases**, lit **Oui** | [ ] Préréglage **Complet**, onglet **Écrire** activé, pictogrammes seuls désactivé |
| Bruits : **Oui, souvent** | [ ] Volume à **50 %**, son de réussite **Clochette douce** |
| Images qui bougent : **Oui, souvent** | [ ] **Animations désactivées** |
| Toucher l'écran : **C'est difficile** | [ ] **Grandes images** et **Accès par balayage** activés |

### 1.5 Modifier avant de valider

**Étapes**
1. Sur le récapitulatif, choisissez un autre préréglage d'accueil : chacun est une carte avec ce qu'il montre (« Parler, Ma journée et Jeux… »).
2. Changez un réglage, par exemple activez les animations.
3. Touchez **Modifier mes réponses** (en bas) : vous revenez à la question 1. Revenez au récapitulatif.
4. Touchez **Valider ces réglages** (toujours visible en bas).
5. Allez dans **Compte** → **Réglages sensoriels**.

**Résultat attendu**
- [ ] Le message « L'app est réglée pour [prénom] » s'affiche.
- [ ] Les réglages sensoriels montrent exactement les valeurs du récapitulatif, y compris votre modification.
- [ ] Sur l'accueil de l'enfant, les cartes correspondent au préréglage. Débutant : Parler, Ma journée, Jeux.
- [ ] La carte « Régler l'app pour … » a disparu de l'accueil parent.

### 1.6 Refaire le questionnaire

**Où** : espace parent → **Compte**.

**Étapes**
1. Touchez **⋮** à côté de l'enfant → **Refaire le questionnaire**.
2. Revenez en arrière, puis utilisez la tuile **Refaire le questionnaire** dans la section **Suivi**.

**Résultat attendu**
- [ ] Les deux chemins ouvrent le questionnaire.
- [ ] Les réponses précédentes sont déjà cochées.

### 1.7 Ajouter un 2e enfant

**Où** : **Compte** → **Ajouter un enfant**.

**Résultat attendu**
- [ ] Après l'enregistrement, le questionnaire **ne s'ouvre pas tout seul**.
- [ ] Un message « [prénom] est ajouté. » s'affiche en bas avec le bouton **Régler l'app**, qui ouvre le questionnaire de ce nouvel enfant.
- [ ] Sur l'accueil parent, la carte « Régler l'app pour [prénom] » est là pour ce nouvel enfant.

### 1.8 Les réglages restent après la fermeture

**Étapes** : fermez l'app complètement (en la retirant des applications récentes), puis rouvrez-la.

- [ ] Les réglages et les cartes de l'accueil n'ont pas changé.

---

## 2. Balayage (accès par contacteur)

### 2.1 Activer

**Où** : **Compte** → **Réglages sensoriels** → section **Accès par balayage**.

**Étapes**
1. Activez **Accès par balayage**.
2. Sous **Vitesse**, touchez **2 s**.
3. Revenez à l'espace enfant.

**Résultat attendu**
- [ ] Le texte sous l'interrupteur liste les écrans où le balayage marche.
- [ ] Sur l'accueil de l'enfant, un **cadre orange** passe d'une carte à l'autre toutes les 2 secondes.

### 2.2 Sélectionner par un toucher

**Étapes** : quand le cadre est sur **Ma journée**, touchez **n'importe où** sur l'écran, même loin de la carte.

- [ ] **Ma journée** s'ouvre.

### 2.3 Une carte à la fois (plus de lignes)

**Où** : carte **Parler** (tableau de pictogrammes).

**Étapes**
1. Regardez le cadre pendant quelques secondes.
2. Quand il est sur un pictogramme, touchez l'écran.

**Résultat attendu**
- [ ] Le cadre entoure **une seule carte à la fois**, jamais une ligne entière. Il avance de gauche à droite, puis passe à la ligne suivante.
- [ ] **Un seul toucher** suffit : le pictogramme est ajouté à la phrase et la voix le dit.
- [ ] Ensuite, le balayage recommence à la première carte.
- [ ] Après la dernière carte, il revient à la première.

### 2.4 Tous les écrans concernés

**Étapes** : pour chaque écran, attendez que le cadre se déplace, puis touchez l'écran pour choisir un élément.

- [ ] Accueil de l'enfant
- [ ] Parler (pictogrammes, suggestions, barre de phrase : lire, effacer)
- [ ] Ma journée (boutons de la routine)
- [ ] Tableaux
- [ ] Je choisis (les choix)
- [ ] D'abord / Ensuite (changement de tableau)
- [ ] Dans le terminal de `flutter run`, aucune erreur « ValueNotifier … used after being disposed » ni « widget tree was locked » quand un choix ouvre un autre écran.

### 2.5 Les vitesses, et une vitesse libre

**Où** : **Réglages sensoriels** → **Accès par balayage** → **Vitesse**.

**Étapes**
1. Touchez **1 s**, regardez l'accueil, puis touchez **3 s** et regardez à nouveau.
2. Touchez **Autre**. Dans la fenêtre, utilisez **−** / **+** (par demi-seconde) ou la barre pour choisir **4,5 s**, puis **Choisir**.
3. Rouvrez **Autre** : essayez d'aller sous 0,5 s et au-dessus de 10 s.

**Résultat attendu**
- [ ] La vitesse du cadre change bien à chaque fois.
- [ ] La puce affiche **« Autre · 4,5 s »** et elle est sélectionnée.
- [ ] Sur l'accueil, chaque carte reste allumée 4,5 secondes.
- [ ] Les boutons **−** et **+** se grisent à 0,5 s et à 10 s.
- [ ] **Annuler** ne change rien.

### 2.6 Clavier ou contacteur Bluetooth

**Étapes**
1. Associez le clavier ou le contacteur dans les paramètres Bluetooth du téléphone.
2. Sur l'accueil enfant, appuyez sur **Espace**, puis essayez **Entrée**.

**Résultat attendu**
- [ ] La carte entourée s'ouvre, avec Espace comme avec Entrée.
- [ ] Deux appuis très rapides ne choisissent qu'une seule carte.

### 2.7 Ce qui reste utilisable pendant le balayage

**Résultat attendu**
- [ ] Garder le doigt 3 s sur le **cadenas** ouvre bien le code parent. Le balayage ne gêne pas.
- [ ] Le bouton **Changer d'enfant** (en appareil partagé) marche aussi.
- [ ] Le bouton flottant du **coin calme** marche aussi au doigt.

### 2.7 bis Le coin calme dans le balayage

**Où** : accueil de l'enfant (ou Parler), balayage activé.

- [ ] Après la dernière carte de l'écran, le cadre orange entoure le **nuage** du coin calme (en bas à droite), puis repart à la première carte.
- [ ] Quand le nuage est entouré, un appui n'importe où ouvre le coin calme.

### 2.7 ter Réglages propres à chaque enfant

**Où** : avec deux enfants sur le téléphone.

**Étapes**
1. Enfant A : **Réglages sensoriels** → activez le **balayage** et **Bonne nuit** à 2 h.
2. Changez d'enfant (enfant B), puis ouvrez ses **Réglages sensoriels**.
3. Revenez à l'enfant A.

- [ ] À l'étape 2, l'enfant B a le balayage et Bonne nuit **désactivés** (ses propres réglages).
- [ ] À l'étape 3, l'enfant A a toujours le balayage et Bonne nuit à 2 h.
- [ ] Après la mise à jour, les anciens réglages (communs) restent à l'enfant ouvert en premier ; les autres enfants partent des réglages par défaut.
- [ ] Le mode **appareil partagé** et la façon de changer d'enfant restent les mêmes pour tous les enfants (ce sont des réglages du téléphone).

### 2.8 En arabe

**Étapes** : passez l'enfant en arabe (voir 0.3).

- [ ] Le cadre commence par la carte de **droite** et avance vers la gauche, une carte à la fois.
- [ ] La vitesse libre s'affiche « 4.5 ث ».

### 2.9 Désactiver

**Étapes** : réglages → désactivez **Accès par balayage**.

- [ ] Plus de cadre orange.
- [ ] Toucher une carte l'ouvre normalement.

---

## 3. Fiche d'urgence

La fiche a été refaite. Elle ne garde que ce qui aide vraiment un adulte face à un enfant autiste perdu ou en crise : comment l'aider, qui appeler, sa santé, comment il communique, ce qui le gêne et ce qui le calme.

### 3.1 Ouvrir la fiche parent

**Où** : **Compte** → section **Suivi** → **Fiche d'urgence**. Autre chemin : **⋮** à côté de l'enfant → **Fiche d'urgence**.

**Résultat attendu**
- [ ] Les deux chemins ouvrent la fiche du bon enfant.
- [ ] Le message sur les données privées est visible.
- [ ] Les sections sont dans cet ordre : **Comment l'aider**, **Qui appeler**, **Santé** (en rouge), **Communication**, **Ce qui le gêne, ce qui le calme**.
- [ ] Le bouton **Enregistrer la fiche** est **toujours visible en bas**, même en faisant défiler.

### 3.2 Remplir et enregistrer

**Étapes**
1. **Comment l'aider** : cochez « Parlez doucement, avec des phrases courtes », « Ne me touchez pas sans prévenir » et « Je peux partir en courant ».
2. **Qui appeler** : remplissez 2 contacts (nom, lien, téléphone), dont **votre propre numéro**. Touchez **Ajouter un contact** jusqu'au maximum.
3. **Santé** : Allergies « arachides ». Laissez Médicaments vide.
4. **Communication** : « Est-ce que … parle ? » → **Quelques mots** ; Langues comprises → **Français** et **Darija** ; Moyens → **Pictogrammes**.
5. **Ce qui le gêne** : cochez **Le bruit**. Remplissez **Ce qui le calme**.
6. Regardez le bas de l'écran, puis touchez **Enregistrer la fiche**.
7. Quittez l'écran, puis revenez.

**Résultat attendu**
- [ ] Dès la première modification, « Modifications pas encore enregistrées » apparaît au-dessus du bouton.
- [ ] Au plus **3 contacts** : ensuite, **Ajouter un contact** disparaît.
- [ ] Après l'enregistrement : « Fiche enregistrée. La carte de [prénom] est à jour. » (ou, sans Internet, « Fiche enregistrée sur cet appareil… »).
- [ ] Si le serveur refuse l'écriture, le message le dit avec le code d'erreur (par exemple `permission-denied`). **Notez ce code** s'il apparaît : il indique la cause exacte.
- [ ] Toutes les informations sont toujours là quand on revient.
- [ ] Le bouton **Retirer ce contact** supprime bien un contact.
- [ ] En haut de la fiche, l'en-tête a la couleur préférée de l'enfant et affiche « Parties remplies : X / 5 ». La barre avance quand vous cochez ou remplissez une nouvelle partie.
- [ ] Chaque section a une pastille de couleur (la même que sur la carte), et chaque phrase à cocher a son icône.
- [ ] **Le texte des phrases non cochées se voit** (foncé sur blanc), comme celui des phrases cochées (blanc sur foncé). Vérifiez aussi les puces de **Réglages sensoriels** (vitesse du balayage…) et du questionnaire.
- [ ] Le bouton **Voir la carte** de l'en-tête ouvre l'aperçu.

### 3.3 Hors ligne

**Étapes**
1. Mode avion. Modifiez la fiche, puis enregistrez.
2. Allez côté enfant : la carte montre déjà la modification.
3. Coupez le mode avion.
4. Ouvrez la console Firebase → Firestore → `parents/{votre id}/children/{id de l'enfant}/urgence/fiche`.

**Résultat attendu**
- [ ] Le message « Fiche enregistrée sur cet appareil. Elle sera envoyée au retour d'Internet. » s'affiche.
- [ ] La modification arrive dans Firestore après le retour d'Internet.

### 3.4 « Ma carte » côté enfant

**Étapes**
1. Dans la fiche parent, touchez **Voir « Ma carte »**.
2. Revenez à l'espace enfant (même sans Internet).

**Résultat attendu**
- [ ] Un bouton rouge **Ma carte** est visible sur l'accueil de l'enfant **juste après l'enregistrement**.
- [ ] La carte affiche dans l'ordre :
  - une bande rouge « EN CAS D'URGENCE », puis un en-tête **à la couleur préférée de l'enfant**, avec sa photo ou son avatar, son prénom, son âge et un badge ∞ « Je suis autiste. » (français et arabe) ;
  - **Comment m'aider** (bleu) : chaque phrase cochée a **sa propre icône**, en français et en arabe ;
  - **Appelez** (vert) : chaque contact avec son initiale, son numéro en gras et un **grand bouton vert « [nom] · Appeler »** ;
  - **Santé** (rouge) ;
  - **Comment je communique** (violet), **Ce qui me gêne** (orange) et **Ce qui me calme** (vert).
- [ ] Sur un téléphone avec un **grand texte** ou en **thème sombre**, rien n'est coupé au milieu d'un mot : quand la place manque, le français est au-dessus et l'arabe en dessous, et l'avatar est au-dessus du prénom.
- [ ] Changez la couleur préférée de l'enfant (**⋮** → **Modifier**) : l'en-tête de la carte change de couleur, et le texte reste lisible.
- [ ] Les sections vides (médicaments) ne s'affichent pas.
- [ ] Le bouton **Appeler** ouvre le composeur avec le numéro déjà tapé. N'appelez pas.
- [ ] Avec le texte agrandi à 150 %, rien ne déborde.
- [ ] Le même affichage bilingue apparaît quand l'app est en arabe.

### 3.5 Le bouton n'apparaît pas pour une fiche vide

**Étapes** : avec un 2e enfant qui n'a pas de fiche, regardez son accueil.

- [ ] Pas de bouton **Ma carte**.

### 3.6 Toujours accessible

**Où** : **Accueil** parent → **Actions rapides** → **Accueil de l'enfant** → **Temps limite pour toute l'app**.

**Étapes**
1. Touchez **Autre durée** et réglez **5 min** (la durée la plus courte), puis attendez que le temps soit fini.
2. Sur l'écran « C'est fini pour aujourd'hui », touchez le bouton rouge **Ma carte** en haut, à côté du cadenas.
3. Pendant le mode Bonne nuit (section 5), touchez aussi le bouton rouge en haut de l'écran.

- [ ] Dans les deux cas, la carte s'ouvre, et le retour ramène à l'écran d'avant.
- [ ] Pensez à remettre le temps limite comme avant.

### 3.7 Le PDF à imprimer

**Où** : la fiche parent → **Imprimer au format carte**.

**Étapes** : ouvrez l'aperçu d'impression, puis enregistrez en PDF.

**Résultat attendu**
- [ ] La page A4 contient un recto et un verso côte à côte, entourés d'un trait pointillé de découpe.
- [ ] **Recto** : « EN CAS D'URGENCE », photo, prénom, âge, « Je suis autiste. », puis les contacts à appeler avec leur numéro.
- [ ] **Verso** : « Comment m'aider » (français à gauche, arabe à droite), la santé, puis la parole et le moyen de communication.
- [ ] **L'arabe est bien écrit** : lettres attachées, de droite à gauche, comme dans l'app (« في حالة الطوارئ », « كيف تساعدني »…). Avant, les lettres étaient séparées ou fausses.
- [ ] Le même résultat en **mode avion**.

### 3.8 Sécurité

**Étapes**
1. Ouvrez la **Bibliothèque** partagée et cherchez les infos de la fiche.
2. Connectez-vous avec un **autre compte** qui n'est pas parent de cet enfant.
3. Supprimez un enfant de test qui a une fiche (**⋮** → **Supprimer**).

**Résultat attendu**
- [ ] La fiche n'apparaît nulle part dans la Bibliothèque.
- [ ] L'autre compte ne voit ni l'enfant ni sa fiche.
- [ ] Dans la console Firebase, le dossier `urgence` de l'enfant supprimé a disparu.

### 3.9 Temps limite : une durée au choix

**Où** : **Accueil** parent → **Actions rapides** → **Accueil de l'enfant**.

**Étapes**
1. Section **Temps limite pour toute l'app** : touchez **Autre durée**.
2. Avec **+** / **−** des heures et des minutes (par 5 min), réglez **1 h 20**, puis **Choisir**.
3. Sur la ligne d'une carte (par exemple **Jeux**), touchez l'icône **Règles** (réglettes) → **Temps limite par jour** → **Autre durée** → **25 min** → **Choisir**, puis **Enregistrer**.
4. Touchez **Aucun** pour enlever la limite de l'app.

**Résultat attendu**
- [ ] La puce sélectionnée affiche **« Autre durée · 1 h 20 »**. Les durées proposées (30 min, 1 h, 1 h 30, 2 h) restent là.
- [ ] La durée est gardée après avoir fermé et rouvert l'app.
- [ ] La règle de la carte affiche **« Autre durée · 25 min »**, et la carte se ferme pour l'enfant après 25 min d'utilisation.
- [ ] Les boutons **−** se grisent à 5 min, **+** à 12 h.
- [ ] **Aucun** enlève bien la limite.
- [ ] En arabe : « مدة أخرى » et « 1 س 20 د ».

---

## 4. Écran de veille

### 4.1 Déclenchement

**Où** : **Réglages sensoriels** → section **Repos** → **Écran de veille apaisant** activé. Ensuite, allez sur l'accueil de l'enfant.

**Étapes**
1. Posez le téléphone et ne touchez à rien pendant **2 minutes**.
2. Vérifiez que l'écran du téléphone ne s'éteint pas avant : mettez la mise en veille du téléphone à 5 minutes.

**Résultat attendu**
- [ ] Des bulles de savon pastel montent lentement sur un écran sombre. Elles se dandinent un peu, avec un reflet comme une vraie bulle.
- [ ] Certaines bulles portent un **petit visage qui sourit** (et qui cligne parfois des yeux), une **étoile** ou un **cœur**. De petites étoiles scintillent doucement.
- [ ] Avec les animations coupées, les bulles ne bougent pas.
- [ ] Le texte « Touche l'écran pour revenir » est visible.

### 4.2 Retour où l'enfant était

**Étapes**
1. Ouvrez **Parler** et composez une phrase de 2 pictogrammes.
2. Attendez 2 minutes.
3. Touchez l'écran.

- [ ] On revient sur **Parler**, avec la phrase toujours là.
- [ ] Le même retour avec une touche du clavier Bluetooth.

### 4.3 Sans animations

**Étapes** : coupez les **Animations**, puis attendez 2 minutes.

- [ ] Les bulles sont **fixes**.

### 4.4 Écrans où il ne doit pas se déclencher

**Étapes** : restez 2 min 30 sans toucher sur chacun de ces écrans.

- [ ] Espace parent
- [ ] Coin calme (respiration, J'attends…)
- [ ] Lecture d'une histoire
- [ ] « Comment je me sens ? »
- [ ] « Qui es-tu ? » (appareil partagé)
- [ ] Ma carte
- [ ] À propos

### 4.5 Désactivé

**Étapes** : désactivez **Écran de veille apaisant**, puis attendez 2 min 30 sur l'accueil.

- [ ] Rien ne s'affiche.

---

## 5. Mode « Bonne nuit »

### 5.1 Préparer une routine du soir

**Où** : espace parent → onglet **Routines**.

**Étapes** : créez une routine dont le moment est **Soir**, avec 3 étapes (par ex. pyjama, dents, lit), puis enregistrez.

### 5.2 Déclenchement à l'heure

**Où** : **Réglages sensoriels** → **Repos**.

**Étapes**
1. Activez **Mode « Bonne nuit »**.
2. Touchez **Heure du coucher** et choisissez l'heure actuelle **+ 2 minutes**.
3. Allez sur l'accueil de l'enfant, puis attendez.

**Résultat attendu**
- [ ] L'écran devient sombre et affiche « Bonne nuit, [prénom] ! » avec l'avatar.
- [ ] La voix dit bonne nuit, sauf si le son est coupé.
- [ ] « Dernière étape de ma routine du soir » montre **la dernière étape** de la routine du soir (lit).
- [ ] « Une histoire avant de dormir » ouvre une histoire.
- [ ] Le bouton **Parler** ouvre le tableau de pictogrammes.

### 5.2 bis Heure déjà passée en entrant dans l'espace enfant

La nuit va de l'**heure du coucher** jusqu'à l'heure **« Thème clair à partir de »** des réglages d'affichage (7 h par défaut). Si l'heure du coucher est après cette heure-là, il suffit qu'elle soit passée.

**Où** : **Réglages sensoriels** → **Repos**.

**Étapes**
1. Activez **Mode « Bonne nuit »**.
2. Choisissez une **Heure du coucher déjà passée** (par exemple l'heure actuelle − 10 minutes).
3. Quittez l'espace parent pour aller à l'espace enfant.
4. Sur l'écran Bonne nuit, touchez la flèche **Retour**.
5. Ressortez puis rentrez dans l'espace parent, et revenez à l'espace enfant.
6. Fermez l'app complètement, puis rouvrez-la.

**Résultat attendu**
- [ ] À l'étape 3, l'écran **Bonne nuit** s'affiche tout de suite, au lieu de l'accueil.
- [ ] La flèche **Retour** mène à l'accueil de l'enfant (pour Parler, Ma journée…), sans revenir en boucle sur Bonne nuit.
- [ ] À l'étape 5, l'accueil s'affiche directement : Bonne nuit n'est montré **qu'une fois par nuit**.
- [ ] À l'étape 6, Bonne nuit s'affiche à nouveau à l'ouverture.
- [ ] Les jeux restent fermés (voir 5.4).

### 5.3 Pendant un jeu

**Étapes**
1. Réglez l'heure du coucher à l'heure actuelle + 2 min.
2. Ouvrez **Jeux** et jouez.

- [ ] À l'heure fixée, le jeu se ferme doucement et l'écran Bonne nuit s'ouvre.

### 5.4 Les jeux restent fermés la nuit

**Étapes** : pendant la nuit, essayez d'ouvrir **Jeux**, **Compter**, **Lettres** et **Dessin**.

- [ ] Chaque fois, l'écran Bonne nuit s'ouvre avec « Les jeux dorment aussi. À demain ! ».
- [ ] **Parler**, **Ma journée** et le **coin calme** restent ouverts.

### 5.5 Sans routine du soir

**Étapes** : avec un enfant qui n'a pas de routine du soir, refaites 5.2.

- [ ] Le texte « Au lit ! » remplace l'étape.

### 5.6 Fin du mode

**Étapes** : désactivez **Mode « Bonne nuit »**.

- [ ] Les jeux s'ouvrent à nouveau.

---

## 6. « J'attends » (coin calme)

**Où** : espace enfant → bouton flottant du **coin calme** → **J'attends**.

### 6.1 Durées proposées

**Étapes** : touchez **1 min**.

- [ ] Le grand cercle se vide en 1 minute.
- [ ] À la fin, « C'est fini ! Bravo » s'affiche, avec le son de réussite.
- [ ] Pause, Reprendre et Arrêter marchent.

### 6.2 Autre durée

**Étapes**
1. Touchez **Autre durée**.
2. Avec **+** et **−**, réglez **2** minutes et **30** secondes.
3. Touchez **Commencer**.

**Résultat attendu**
- [ ] La fenêtre « Combien de temps ? » affiche « 2 min 30 s ».
- [ ] Le cercle dure 2 min 30.

### 6.3 Limites

**Étapes**
1. Ouvrez **Autre durée**.
2. Appuyez **très vite** et plusieurs fois sur **−** des minutes, puis sur **−** des secondes.
3. Appuyez ensuite sur **+** des minutes jusqu'au bout.

**Résultat attendu**
- [ ] La durée ne descend jamais sous **15 s**.
- [ ] Elle ne monte jamais au-dessus de **60 min**.

### 6.4 Les durées libres sont gardées, et on peut les supprimer

**Étapes**
1. Lancez une durée libre, par exemple 2 min 30, puis touchez **Arrêter**.
2. Lancez une autre durée libre, par exemple 45 s, puis **Arrêter**.
3. Quittez le coin calme, puis revenez dans **J'attends**.
4. Touchez **Supprimer des durées** (bouton encadré sous les cartes, faites défiler si besoin).
5. Touchez la carte **2 min 30 s**, puis **Terminé**.
6. Autre façon : gardez le doigt appuyé sur la carte **45 s** → **Supprimer**.

**Résultat attendu**
- [ ] À l'étape 3, les cartes **« 45 s »** puis **« 2 min 30 s »** sont proposées après 10 min (la plus récente d'abord, 4 au plus).
- [ ] À l'étape 4, une croix rouge apparaît sur les durées libres, « Autre durée » se cache et « Touchez une durée pour la supprimer. » s'affiche. Les durées proposées (1, 2, 5, 10 min) n'ont pas de croix.
- [ ] À l'étape 5, la carte disparaît sans lancer le minuteur. Elle ne revient pas après avoir fermé l'app.
- [ ] À l'étape 6, une fenêtre demande « Supprimer 45 s » ; **Supprimer** la retire, **Annuler** la garde.
- [ ] Quand il n'y a plus de durée libre, le bouton **Supprimer des durées** disparaît.

### 6.5 En arabe

**Étapes** : passez l'enfant en arabe, puis refaites 6.2.

- [ ] « مدة أخرى » s'affiche.
- [ ] La durée s'affiche comme « 2 دقيقة و30 ثانية ».

---

## 7. Aide : téléphone sans langue arabe

**Où** : espace parent → **Compte** → **Aide et questions** → section **Téléphone sans langue arabe**.

### 7.1 Les questions s'affichent

- [ ] 7 questions : voix arabe, **quelles voix installer**, **eSpeak NG**, clavier arabe, app en arabe, « Je répète », **ordinateur (navigateur)**.
- [ ] Chaque question se déplie avec des étapes numérotées.
- [ ] La même chose avec l'espace parent en arabe : « هاتف بدون اللغة العربية ».

### 7.2 Suivre les étapes « voix arabe » sur un vrai téléphone

**Étapes**
1. Sur un téléphone **sans voix arabe**, passez l'enfant en arabe.
2. Vérifiez que le message « Pas de voix arabe sur ce téléphone » apparaît.
3. Suivez les étapes de l'aide dans les paramètres du téléphone.
4. Revenez dans l'app et touchez **Vérifier à nouveau**.

**Résultat attendu**
- [ ] Les étapes correspondent aux menus du téléphone. Notez la marque si ce n'est pas le cas.
- [ ] Après installation, le message disparaît et les mots sont dits en arabe.

### 7.2 bis eSpeak NG

**Étapes**
1. Ouvrez la question « J'ai installé eSpeak NG : comment l'utiliser avec Sawti ? » et suivez-la sur votre téléphone.
2. Fermez Sawti complètement, puis rouvrez-la. Mettez l'enfant en arabe, puis ouvrez **Parler** et touchez un pictogramme.

**Résultat attendu**
- [ ] Le mot est dit en arabe par eSpeak NG, sans le mettre comme moteur par défaut.
- [ ] Les mots en français gardent la voix habituelle du téléphone.

### 7.2 ter Sur ordinateur

**Étapes** : sous Windows, suivez la question « Sur ordinateur (navigateur)… », fermez puis rouvrez Chrome et lancez l'app web.

- [ ] Les mots arabes sont dits à voix haute.

### 7.3 Clavier arabe

**Étapes**
1. Suivez les étapes pour ajouter le clavier arabe.
2. Allez dans **Pictos** → **Ajouter**, puis écrivez le mot arabe.

- [ ] On peut écrire en arabe dans le champ.

### 7.4 « Je répète » en arabe

**Étapes**
1. Suivez les étapes de la saisie vocale arabe.
2. Côté enfant, ouvrez **Compter** → mode **Je répète**, puis dites les nombres en arabe.

- [ ] Les nombres sont reconnus.
- [ ] Sans la saisie vocale arabe, le bouton **Suivant** permet quand même d'avancer.

---

## 8. Logo

### 8.1 Icône et écran de démarrage

**Étapes**
1. Après la réinstallation (0.2), regardez l'icône dans la liste des applications.
2. Fermez l'app, puis rouvrez-la en thème clair du téléphone.
3. Passez le **téléphone** en thème sombre (Paramètres → Affichage), puis rouvrez l'app.

**Résultat attendu**
- [ ] L'icône Android est **seulement le motif** (l'enfant qui fait coucou et sa bulle dorée « ••• »), **sans carré blanc, ni fond crème, ni fond noir**, bien centré et non coupé. Si l'ancienne icône reste affichée, désinstallez l'app puis redémarrez le téléphone (le lanceur garde les icônes en mémoire). Sur certains Huawei, le lanceur ajoute lui-même un cadre à toutes les icônes : c'est un réglage du téléphone. (Sur iPhone, l'icône garde son fond crème : Apple l'exige.)
- [ ] Sous l'icône, le nom est **Sawti** (et non « autism_app »).
- [ ] Écran de démarrage clair (fond crème) en thème clair.
- [ ] Écran de démarrage sombre (fond bleu nuit) en thème sombre.

### 8.1 bis Écran de démarrage animé

**Étapes**
1. Fermez l'app complètement (retirez-la des applications récentes), puis rouvrez-la.
2. Rouvrez-la encore une fois et touchez l'écran pendant l'animation.
3. Coupez les **Animations** (**Réglages sensoriels**), fermez l'app complètement, puis rouvrez-la.
4. Passez le **téléphone** en thème sombre, puis rouvrez l'app.

**Résultat attendu**
- [ ] Après le logo fixe du téléphone, le même logo s'anime au même endroit, sans saut : coucou, bouche, clignement, points qui sautent. « Sawti » apparaît doucement dessous.
- [ ] Au bout d'environ 3 secondes, l'écran s'efface en fondu sur le premier écran de l'app.
- [ ] Un toucher passe l'animation tout de suite.
- [ ] Animations coupées : pas d'écran animé, l'app s'ouvre directement après le logo fixe.
- [ ] Thème sombre du téléphone : fond bleu nuit, nom en blanc.
- [ ] Revenir dans l'app depuis l'écran d'accueil du téléphone, sans l'avoir fermée : pas d'animation.

### 8.2 Le logo animé dans l'app

**Où** : onboarding (première page), écran de connexion parent (en haut), **Compte** → **À propos** (logo avec le nom), **Compte** → **Aide et questions** (en haut).

**Étapes**
1. Ouvrez chaque écran et regardez le logo dès l'arrivée.
2. Touchez le logo quand il est au repos.
3. Coupez les **Animations** dans les **Réglages sensoriels**, puis rouvrez les écrans.
4. Passez l'espace parent en thème sombre et regardez à nouveau.

**Résultat attendu**
- [ ] À l'arrivée, l'enfant fait coucou, sa bouche parle, ses yeux clignent et les 3 points de la bulle sautent l'un après l'autre.
- [ ] L'animation se joue **2 fois**, puis le logo reste immobile.
- [ ] Toucher le logo rejoue l'animation.
- [ ] Animations coupées : le logo est fixe, et le toucher ne fait rien.
- [ ] Thème sombre : cheveux et t-shirt plus clairs, le nom « Sawti » en blanc, tout est bien visible.
- [ ] Avec l'app en arabe, le logo et le nom s'affichent bien.

### 8.3 PDF

**Étapes**
1. Onglet **Progrès** → exportez le rapport PDF.
2. Ouvrez aussi le PDF de la fiche d'urgence (3.7).

- [ ] Le logo est en noir et blanc, en haut à droite.

### 8.4 Widget Android

**Avant** : l'app doit être installée **sur le téléphone** (`flutter run` sur Android, pas le navigateur) et ouverte au moins une fois.

**Étapes — depuis l'app (le plus simple)**
1. Espace parent → **Accueil** : carte **Widget « Ma journée »** (sous « Aujourd'hui »).
2. Touchez **Ajouter à l'écran d'accueil**.
3. Si le téléphone affiche sa fenêtre « Ajouter » : confirmez, puis placez le widget. Sinon, l'app affiche les étapes à suivre à la main.

**Étapes — à la main**
1. Sur l'écran d'accueil du téléphone, **rapprochez deux doigts** (pincement) sur un espace vide. Sur beaucoup de Huawei / Honor, l'appui long ne suffit pas, c'est le pincement qui ouvre le menu.
2. Touchez **Widgets** (ou **Cartes de service**) en bas.
3. Cherchez **Sawti** → « Ma journée », puis faites-le glisser sur l'écran.
4. Si « Sawti » n'apparaît pas dans la liste : ouvrez l'app une fois, puis redémarrez le téléphone.

- [ ] La carte **Widget « Ma journée »** est visible dans l'accueil parent (téléphone Android seulement) ; **Masquer** la cache ; **Comment faire ?** montre les étapes.
- [ ] Le widget montre la prochaine étape de la routine de l'enfant ; un appui ouvre « Ma journée ».

- [ ] Le petit logo est visible dans le widget, en thème clair et en thème sombre.

### 8.5 Rappel de routine et icône de notification

**À quoi sert le rappel** : chaque jour à l'heure choisie, le téléphone affiche une notification « C'est l'heure de la routine … de [prénom] », pour penser à lancer la routine avec l'enfant. Ça marche **sur l'app Android ou iPhone**, pas dans le navigateur (`flutter run -d chrome`).

**Étapes**
1. Dans le **navigateur** : **Routines** → ouvrez une routine → **Heure de rappel** → choisissez une heure.
2. Sur le **téléphone Android** : la même chose avec l'heure actuelle + 3 min, acceptez les notifications quand le téléphone le demande, puis **enregistrez** la routine.
3. Verrouillez le téléphone et attendez.

**Résultat attendu**
- [ ] Sous « Heure de rappel », une phrase explique à quoi sert le rappel.
- [ ] Dans le navigateur, le message dit que les rappels arrivent sur le téléphone, pas dans le navigateur. Il ne dit plus « Notifications refusées ».
- [ ] Sur le téléphone, la notification arrive (à quelques minutes près : Android la regroupe pour économiser la batterie).
- [ ] Dans la barre du haut, l'icône est le logo blanc, et non un carré blanc.
- [ ] Si vous avez refusé les notifications, le message indique où les autoriser : Paramètres → Applications → Sawti → Notifications.

### 8.6 Les fichiers du logo pour l'équipe

**Où** : sur l'ordinateur, dans le dossier `docs/logo/`.

**Étapes**
1. Ouvrez `logo_planche.png`.
2. Ouvrez `logo_anim.gif`.
3. Ouvrez `logo_animated.svg` dans Chrome.

**Résultat attendu**
- [ ] `logo_planche.png` montre les versions claire, sombre, monochrome, l'icône, la version 48 px et 6 images de l'animation.
- [ ] `logo_anim.gif` montre l'animation en boucle.
- [ ] `logo_animated.svg` est animé dans Chrome.
- [ ] Pour modifier le logo : changez `tool/logo/generate_logo.py`, lancez `python tool/logo/generate_logo.py`, puis `dart run flutter_launcher_icons` et `dart run flutter_native_splash:create`.

---

## 9. Finitions de l'interface

### 9.1 Squelettes de chargement

**Étapes**
1. Activez le mode avion, fermez l'app, rouvrez-la. Ou utilisez une connexion lente.
2. Ouvrez vite chacun de ces écrans parent :
   - Accueil, Routines, Pictos, Progrès ;
   - Historique et Statistiques (depuis Progrès) ;
   - Bibliothèque, Histoires ;
   - Agenda, Notes, Objectifs (depuis les **Actions rapides**) ;
   - Espace thérapeute (avec un compte thérapeute).

**Résultat attendu**
- [ ] Pendant le chargement, des **barres grises qui pulsent doucement** s'affichent, au lieu d'une roue qui tourne.
- [ ] Animations coupées : les barres grises sont **fixes**.

### 9.2 États vides

**Étapes** : avec un enfant neuf, sans données, ouvrez chaque écran.

- [ ] **Dessins** (galerie parent) : une icône et un message.
- [ ] **Agenda** sans événement : une icône et un message.
- [ ] **Objectifs** sans objectif : une icône et un message.
- [ ] **Notes** sans note : une icône et un message.
- [ ] **Bibliothèque** sans modèle : une icône et un message.
- [ ] **Pictos** → **Ajouter** → **Chercher** « zzzz » : une icône et le message « aucun résultat ».

### 9.3 Transitions

**Étapes** : ouvrez plusieurs écrans, puis revenez en arrière.

- [ ] Chaque page apparaît avec un **fondu doux** et un léger glissement vers le haut, partout pareil.
- [ ] Animations coupées : les pages changent **sans transition**.

---

## 10. Vérifications pour chaque nouvel écran

À refaire pour : **questionnaire**, **fiche d'urgence**, **Ma carte**, **Bonne nuit**, **écran de veille**, **Autre durée**, et l'**accueil avec balayage**. Pour chaque ligne, utilisez le geste du tableau 0.3.

| Vérification | Questionnaire | Fiche | Ma carte | Bonne nuit | Veille | Autre durée | Balayage |
|---|---|---|---|---|---|---|---|
| Français : aucun texte du type `setup.xxx` | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Arabe : tout traduit, écran de droite à gauche | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Mode avion : l'écran marche | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Tablette en portrait et en paysage : pas de bandes jaunes et noires | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Thème sombre lisible | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Contraste élevé lisible | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Texte à 150 % : rien de coupé | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| Animations coupées : rien ne bouge | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |

**Contrôle parental**
- [ ] Depuis l'espace enfant, on ne peut pas ouvrir le questionnaire, la fiche d'urgence ni les réglages sans le code parent.

**Appareil partagé** (**Réglages sensoriels** → **Appareil partagé** activé, avec 2 enfants)
- [ ] Chaque enfant a sa propre fiche d'urgence : le bouton **Ma carte** montre la bonne carte.
- [ ] Le questionnaire de chaque enfant règle les cartes de son propre accueil.
