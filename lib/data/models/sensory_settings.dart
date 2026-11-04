/// Taille des pictogrammes, avec la taille en pixels associée.
enum TailleImages {
  petite(80),
  moyenne(110),
  grande(140);

  const TailleImages(this.pixels);
  final double pixels;
}

/// La "fiche" des réglages sensoriels choisis par le parent.
class SensorySettings {
  final bool sonActive;
  final double volume; // entre 0.0 et 1.0
  final bool animationsActives;
  final TailleImages tailleImages;
  final bool contrasteEleve;

  const SensorySettings({
    this.sonActive = true,
    this.volume = 1.0,
    this.animationsActives = true,
    this.tailleImages = TailleImages.moyenne,
    this.contrasteEleve = false,
  });

  /// Copie la fiche en changeant seulement certaines valeurs.
  SensorySettings copyWith({
    bool? sonActive,
    double? volume,
    bool? animationsActives,
    TailleImages? tailleImages,
    bool? contrasteEleve,
  }) {
    return SensorySettings(
      sonActive: sonActive ?? this.sonActive,
      volume: volume ?? this.volume,
      animationsActives: animationsActives ?? this.animationsActives,
      tailleImages: tailleImages ?? this.tailleImages,
      contrasteEleve: contrasteEleve ?? this.contrasteEleve,
    );
  }

  Map<String, dynamic> toMap() => {
        'sonActive': sonActive,
        'volume': volume,
        'animationsActives': animationsActives,
        'tailleImages': tailleImages.name,
        'contrasteEleve': contrasteEleve,
      };

  factory SensorySettings.fromMap(Map<String, dynamic> map) {
    return SensorySettings(
      sonActive: map['sonActive'] as bool? ?? true,
      volume: (map['volume'] as num?)?.toDouble() ?? 1.0,
      animationsActives: map['animationsActives'] as bool? ?? true,
      tailleImages: TailleImages.values.firstWhere(
        (t) => t.name == map['tailleImages'],
        orElse: () => TailleImages.moyenne,
      ),
      contrasteEleve: map['contrasteEleve'] as bool? ?? false,
    );
  }
}