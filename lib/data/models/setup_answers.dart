import 'home_layout.dart';
import 'sensory_settings.dart';

/// Tranche d'âge choisie dans le questionnaire.
enum AgeGroup {
  small, // 2 à 4 ans
  middle, // 5 à 7 ans
  big, // 8 à 11 ans
  teen; // 12 ans et plus

  /// La tranche qui correspond à [age] (âge de la fiche enfant).
  static AgeGroup fromAge(int age) => switch (age) {
    <= 4 => AgeGroup.small,
    <= 7 => AgeGroup.middle,
    <= 11 => AgeGroup.big,
    _ => AgeGroup.teen,
  };
}

/// « Parle-t-il ? »
enum Speech { yes, fewWords, no }

/// « Lit-il ? »
enum Reading { yes, someWords, no }

/// Réponses du questionnaire de configuration intelligente (6 questions).
/// Gardées dans la fiche de l'enfant (champ `profil.questionnaire`) pour
/// pré-remplir le questionnaire quand le parent le refait.
class SetupAnswers {
  const SetupAnswers({
    this.age = AgeGroup.middle,
    this.speech = Speech.fewWords,
    this.reading = Reading.no,
    this.soundSensitive = false,
    this.motionSensitive = false,
    this.touchEasy = true,
  });

  final AgeGroup age;
  final Speech speech;
  final Reading reading;

  /// Sensible aux sons ?
  final bool soundSensitive;

  /// Sensible aux mouvements à l'écran ?
  final bool motionSensitive;

  /// À l'aise avec le toucher ? (Non : accès par balayage proposé.)
  final bool touchEasy;

  SetupAnswers copyWith({
    AgeGroup? age,
    Speech? speech,
    Reading? reading,
    bool? soundSensitive,
    bool? motionSensitive,
    bool? touchEasy,
  }) {
    return SetupAnswers(
      age: age ?? this.age,
      speech: speech ?? this.speech,
      reading: reading ?? this.reading,
      soundSensitive: soundSensitive ?? this.soundSensitive,
      motionSensitive: motionSensitive ?? this.motionSensitive,
      touchEasy: touchEasy ?? this.touchEasy,
    );
  }

  /// Préréglage de l'accueil : Débutant pour un petit ou un enfant qui ne
  /// parle ni ne lit encore, Complet pour un grand qui lit, sinon
  /// Intermédiaire.
  HomePreset get preset {
    if (age == AgeGroup.small) return HomePreset.beginner;
    if (speech == Speech.no && reading == Reading.no) {
      return HomePreset.beginner;
    }
    if ((age == AgeGroup.big || age == AgeGroup.teen) &&
        reading != Reading.no) {
      return HomePreset.complete;
    }
    return HomePreset.intermediate;
  }

  /// Les réglages conseillés, à partir de [current] (les réglages qui ne
  /// dépendent pas du questionnaire ne changent pas).
  SensorySettings recommend(SensorySettings current) {
    final bigImages = !touchEasy || age == AgeGroup.small;
    return current.copyWith(
      sonActive: true,
      // Enfant sensible aux sons : voix et sons plus doux, clochette au
      // lieu des applaudissements.
      volume: soundSensitive ? 0.5 : 1.0,
      sonReussite: soundSensitive
          ? SonReussite.clochette
          : SonReussite.applaudissements,
      vitesseVoix: speech == Speech.no ? VitesseVoix.lente : VitesseVoix.normale,
      animationsActives: !motionSensitive,
      tailleImages: bigImages ? TailleImages.grande : TailleImages.moyenne,
      pictosSeuls: reading == Reading.no,
      ongletEcrire: reading != Reading.no,
      balayage: !touchEasy,
    );
  }

  Map<String, dynamic> toMap() => {
    'age': age.name,
    'parle': speech.name,
    'lit': reading.name,
    'sons': soundSensitive,
    'mouvements': motionSensitive,
    'toucher': touchEasy,
  };

  /// `null` si le questionnaire n'a jamais été rempli.
  static SetupAnswers? fromMap(Object? raw) {
    if (raw is! Map) return null;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.firstWhere((v) => v.name == name, orElse: () => fallback);
    return SetupAnswers(
      age: pick(AgeGroup.values, raw['age'], AgeGroup.middle),
      speech: pick(Speech.values, raw['parle'], Speech.fewWords),
      reading: pick(Reading.values, raw['lit'], Reading.no),
      soundSensitive: raw['sons'] == true,
      motionSensitive: raw['mouvements'] == true,
      touchEasy: raw['toucher'] != false,
    );
  }
}
