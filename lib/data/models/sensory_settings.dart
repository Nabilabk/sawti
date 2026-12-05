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

/// Choix du thème par le parent.
enum ModeTheme {
  /// Clair le jour, sombre le soir, selon [SensorySettings.clairDe] et
  /// [SensorySettings.sombreDe].
  auto,
  clair,
  sombre,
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
    );
  }
}
