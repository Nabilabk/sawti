/// Taille des pictogrammes, avec la taille en pixels associée.
enum TailleImages {
  petite(80),
  moyenne(110),
  grande(140);

  const TailleImages(this.pixels);
  final double pixels;
}

/// Vitesse de la voix. `rate` est la valeur envoyée à la synthèse vocale.
enum VitesseVoix {
  // 0.35 : environ 70 % de la vitesse normale (0.2 donnait un effet de
  // ralenti difficile à comprendre).
  lente(0.35),
  normale(0.5);

  const VitesseVoix(this.rate);
  final double rate;
}

/// Taille du texte choisie par le parent. Elle s'ajoute à celle du
/// téléphone : 125 % ici et 120 % dans le téléphone donnent 150 %.
enum TailleTexte {
  normale(1.0),
  grande(1.25),
  tresGrande(1.5);

  const TailleTexte(this.facteur);
  final double facteur;
}

/// Choix du thème par le parent.
enum ModeTheme {
  /// Clair le jour, sombre le soir, selon [SensorySettings.clairDe] et
  /// [SensorySettings.sombreDe].
  auto,
  clair,
  sombre,
}

/// Son joué quand l'enfant réussit (fin de respiration, thermomètre,
/// compter…).
enum SonReussite {
  clochette,
  applaudissements,

  /// Son court importé par le parent (« Mon son »).
  perso,
  aucun,
}

/// Phrase dite à la réussite : « Bravo ! », « Super ! », ou la phrase
/// enregistrée par le parent.
enum PhraseReussite { bravo, superbe, enregistree }

/// Appareil partagé : ce qu'il faut pour ouvrir l'espace d'un enfant dans
/// « Qui es-tu ? ».
enum ChangementEnfant {
  /// Un appui sur l'avatar suffit (comme avant).
  libre,

  /// Un adulte tape le code parent.
  codeParent,

  /// L'enfant touche ses 3 images secrètes, dans l'ordre.
  codeImage,
}

/// La mascotte qui guide l'enfant dans les jeux (animation Lottie), ou
/// aucune.
enum Mascotte {
  chat,
  ours,
  lapin,
  aucune;

  /// L'animation de la mascotte, `null` si elle est désactivée.
  String? get animation =>
      this == aucune ? null : 'assets/animations/mascotte_$name.json';
}

/// La "fiche" des réglages sensoriels choisis par le parent.
class SensorySettings {
  final bool sonActive;
  final double volume; // entre 0.0 et 1.0
  final bool animationsActives;
  final TailleImages tailleImages;
  final bool contrasteEleve;

  /// Ancien interrupteur « Mode sombre », gardé pour la compatibilité :
  /// le thème est maintenant choisi par [modeTheme].
  final bool modeSombre;
  final VitesseVoix vitesseVoix;

  /// Écran « Comment je me sens ? » à la première ouverture du jour.
  final bool checkinHumeur;
  final bool modeVerrouille;

  /// Onglet « Écrire » dans « Parler » (clavier), pour un enfant qui
  /// commence à lire. Masqué par défaut.
  final bool ongletEcrire;

  /// Automatique (par défaut), toujours clair ou toujours sombre.
  final ModeTheme modeTheme;

  /// En automatique : heure du passage au thème clair (minutes depuis
  /// minuit, 420 = 7 h).
  final int clairDe;

  /// En automatique : heure du passage au thème sombre (1140 = 19 h).
  final int sombreDe;

  /// Police facile à lire (Atkinson Hyperlegible) dans toute l'app.
  final bool policeFacile;

  /// Taille du texte : 100 %, 125 % ou 150 %.
  final TailleTexte tailleTexte;

  /// Pictogrammes seuls : les mots sous les images sont masqués (enfants
  /// qui ne lisent pas). La voix et TalkBack disent toujours le mot.
  final bool pictosSeuls;

  /// Appareil partagé (école, centre, fratrie) : au démarrage, l'écran
  /// « Qui es-tu ? » laisse chaque enfant choisir son avatar. Réglage de
  /// l'appareil, pas d'un enfant.
  final bool appareilPartage;

  /// Appareil partagé : protection du changement d'enfant. Code parent
  /// par défaut : un enfant ne peut pas ouvrir seul l'espace d'un autre.
  final ChangementEnfant changementEnfant;

  /// Son de réussite : applaudissements par défaut (comme avant).
  final SonReussite sonReussite;

  /// Phrase d'encouragement : « Bravo ! » par défaut.
  final PhraseReussite phraseReussite;

  /// Petite vibration à chaque réussite (téléphone, tablette).
  final bool vibration;

  /// Accès par balayage (enfants avec des difficultés motrices) : les
  /// éléments de l'écran s'allument l'un après l'autre, un appui n'importe
  /// où (ou la barre d'espace, ou un contacteur) choisit l'élément allumé.
  final bool balayage;

  /// Temps pendant lequel chaque élément reste allumé, en secondes :
  /// 1, 2 ou 3 s proposés, ou une durée choisie par le parent
  /// ([vitesseBalayageMin] à [vitesseBalayageMax], par demi-seconde).
  final double vitesseBalayage;

  /// Écran de veille apaisant après 2 minutes sans toucher l'écran.
  final bool ecranVeille;

  /// Mode « Bonne nuit » à l'heure du coucher.
  final bool bonneNuit;

  /// Heure du coucher (minutes depuis minuit, 1230 = 20 h 30).
  final int heureCoucher;

  /// Vitesses de balayage proposées au parent, en secondes.
  static const List<double> vitessesBalayage = [1, 2, 3];
  static const double vitesseBalayageMin = 0.5;
  static const double vitesseBalayageMax = 10;

  /// [seconds] ramené entre le minimum et le maximum, à la demi-seconde.
  static double vitesseValide(num seconds) =>
      ((seconds.clamp(vitesseBalayageMin, vitesseBalayageMax) * 2).round() / 2)
          .toDouble();

  /// Caméra du « Miroir des émotions ». Rien n'est enregistré ni envoyé :
  /// le visage est analysé sur l'appareil. Coupée : l'enfant valide chaque
  /// défi par un appui.
  final bool cameraMiroir;

  /// Mascotte qui montre quoi faire dans les jeux.
  final Mascotte mascotte;

  const SensorySettings({
    this.sonActive = true,
    this.volume = 1.0,
    this.animationsActives = true,
    this.tailleImages = TailleImages.moyenne,
    this.contrasteEleve = false,
    this.modeSombre = false,
    this.vitesseVoix = VitesseVoix.normale,
    this.checkinHumeur = true,
    this.modeVerrouille = false,
    this.ongletEcrire = false,
    this.modeTheme = ModeTheme.auto,
    this.clairDe = 7 * 60,
    this.sombreDe = 19 * 60,
    this.policeFacile = false,
    this.tailleTexte = TailleTexte.normale,
    this.pictosSeuls = false,
    this.appareilPartage = false,
    this.changementEnfant = ChangementEnfant.codeParent,
    this.sonReussite = SonReussite.applaudissements,
    this.phraseReussite = PhraseReussite.bravo,
    this.vibration = false,
    this.balayage = false,
    this.vitesseBalayage = 2.0,
    this.ecranVeille = true,
    this.bonneNuit = false,
    this.heureCoucher = 20 * 60 + 30,
    this.cameraMiroir = true,
    this.mascotte = Mascotte.chat,
  });

  /// Copie la fiche en changeant seulement certaines valeurs.
  SensorySettings copyWith({
    bool? sonActive,
    double? volume,
    bool? animationsActives,
    TailleImages? tailleImages,
    bool? contrasteEleve,
    bool? modeSombre,
    VitesseVoix? vitesseVoix,
    bool? checkinHumeur,
    bool? modeVerrouille,
    bool? ongletEcrire,
    ModeTheme? modeTheme,
    int? clairDe,
    int? sombreDe,
    bool? policeFacile,
    TailleTexte? tailleTexte,
    bool? pictosSeuls,
    bool? appareilPartage,
    ChangementEnfant? changementEnfant,
    SonReussite? sonReussite,
    PhraseReussite? phraseReussite,
    bool? vibration,
    bool? balayage,
    double? vitesseBalayage,
    bool? ecranVeille,
    bool? bonneNuit,
    int? heureCoucher,
    bool? cameraMiroir,
    Mascotte? mascotte,
  }) {
    return SensorySettings(
      sonActive: sonActive ?? this.sonActive,
      volume: volume ?? this.volume,
      animationsActives: animationsActives ?? this.animationsActives,
      tailleImages: tailleImages ?? this.tailleImages,
      contrasteEleve: contrasteEleve ?? this.contrasteEleve,
      modeSombre: modeSombre ?? this.modeSombre,
      vitesseVoix: vitesseVoix ?? this.vitesseVoix,
      checkinHumeur: checkinHumeur ?? this.checkinHumeur,
      modeVerrouille: modeVerrouille ?? this.modeVerrouille,
      ongletEcrire: ongletEcrire ?? this.ongletEcrire,
      modeTheme: modeTheme ?? this.modeTheme,
      clairDe: clairDe ?? this.clairDe,
      sombreDe: sombreDe ?? this.sombreDe,
      policeFacile: policeFacile ?? this.policeFacile,
      tailleTexte: tailleTexte ?? this.tailleTexte,
      pictosSeuls: pictosSeuls ?? this.pictosSeuls,
      appareilPartage: appareilPartage ?? this.appareilPartage,
      changementEnfant: changementEnfant ?? this.changementEnfant,
      sonReussite: sonReussite ?? this.sonReussite,
      phraseReussite: phraseReussite ?? this.phraseReussite,
      vibration: vibration ?? this.vibration,
      balayage: balayage ?? this.balayage,
      vitesseBalayage: vitesseBalayage ?? this.vitesseBalayage,
      ecranVeille: ecranVeille ?? this.ecranVeille,
      bonneNuit: bonneNuit ?? this.bonneNuit,
      heureCoucher: heureCoucher ?? this.heureCoucher,
      cameraMiroir: cameraMiroir ?? this.cameraMiroir,
      mascotte: mascotte ?? this.mascotte,
    );
  }

  /// Durée à utiliser pour une animation : zéro si le parent les a coupées.
  Duration duration(Duration normal) =>
      animationsActives ? normal : Duration.zero;

  Map<String, dynamic> toMap() => {
    'sonActive': sonActive,
    'volume': volume,
    'animationsActives': animationsActives,
    'tailleImages': tailleImages.name,
    'contrasteEleve': contrasteEleve,
    'modeSombre': modeSombre,
    'vitesseVoix': vitesseVoix.name,
    'checkinHumeur': checkinHumeur,
    'modeVerrouille': modeVerrouille,
    'ongletEcrire': ongletEcrire,
    'modeTheme': modeTheme.name,
    'clairDe': clairDe,
    'sombreDe': sombreDe,
    'policeFacile': policeFacile,
    'tailleTexte': tailleTexte.name,
    'pictosSeuls': pictosSeuls,
    'appareilPartage': appareilPartage,
    'changementEnfant': changementEnfant.name,
    'sonReussite': sonReussite.name,
    'phraseReussite': phraseReussite.name,
    'vibration': vibration,
    'balayage': balayage,
    'vitesseBalayage': vitesseBalayage,
    'ecranVeille': ecranVeille,
    'bonneNuit': bonneNuit,
    'heureCoucher': heureCoucher,
    'cameraMiroir': cameraMiroir,
    'mascotte': mascotte.name,
  };

  factory SensorySettings.fromMap(Map<String, dynamic> map) {
    final ancienSombre = map['modeSombre'] as bool? ?? false;
    return SensorySettings(
      sonActive: map['sonActive'] as bool? ?? true,
      volume: (map['volume'] as num?)?.toDouble() ?? 1.0,
      animationsActives: map['animationsActives'] as bool? ?? true,
      tailleImages: TailleImages.values.firstWhere(
        (t) => t.name == map['tailleImages'],
        orElse: () => TailleImages.moyenne,
      ),
      contrasteEleve: map['contrasteEleve'] as bool? ?? false,
      modeSombre: ancienSombre,
      vitesseVoix: VitesseVoix.values.firstWhere(
        (v) => v.name == map['vitesseVoix'],
        orElse: () => VitesseVoix.normale,
      ),
      checkinHumeur: map['checkinHumeur'] as bool? ?? true,
      modeVerrouille: map['modeVerrouille'] as bool? ?? false,
      ongletEcrire: map['ongletEcrire'] as bool? ?? false,
      // Réglage absent (ancienne version de l'app) : un parent qui avait
      // activé « Mode sombre » reste en sombre, sinon automatique.
      modeTheme: ModeTheme.values.firstWhere(
        (m) => m.name == map['modeTheme'],
        orElse: () => ancienSombre ? ModeTheme.sombre : ModeTheme.auto,
      ),
      clairDe: (map['clairDe'] as num?)?.toInt() ?? 7 * 60,
      sombreDe: (map['sombreDe'] as num?)?.toInt() ?? 19 * 60,
      policeFacile: map['policeFacile'] as bool? ?? false,
      tailleTexte: TailleTexte.values.firstWhere(
        (t) => t.name == map['tailleTexte'],
        orElse: () => TailleTexte.normale,
      ),
      pictosSeuls: map['pictosSeuls'] as bool? ?? false,
      appareilPartage: map['appareilPartage'] as bool? ?? false,
      changementEnfant: ChangementEnfant.values.firstWhere(
        (v) => v.name == map['changementEnfant'],
        orElse: () => ChangementEnfant.codeParent,
      ),
      sonReussite: SonReussite.values.firstWhere(
        (v) => v.name == map['sonReussite'],
        orElse: () => SonReussite.applaudissements,
      ),
      phraseReussite: PhraseReussite.values.firstWhere(
        (v) => v.name == map['phraseReussite'],
        orElse: () => PhraseReussite.bravo,
      ),
      vibration: map['vibration'] as bool? ?? false,
      balayage: map['balayage'] as bool? ?? false,
      vitesseBalayage: switch (map['vitesseBalayage']) {
        final num v => vitesseValide(v),
        _ => 2.0,
      },
      ecranVeille: map['ecranVeille'] as bool? ?? true,
      bonneNuit: map['bonneNuit'] as bool? ?? false,
      heureCoucher: (map['heureCoucher'] as num?)?.toInt() ?? 20 * 60 + 30,
      cameraMiroir: map['cameraMiroir'] as bool? ?? true,
      mascotte: Mascotte.values.firstWhere(
        (m) => m.name == map['mascotte'],
        orElse: () => Mascotte.chat,
      ),
    );
  }
}
