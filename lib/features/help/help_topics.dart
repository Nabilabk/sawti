import 'package:easy_localization/easy_localization.dart';

/// Les sujets de l'aide : une question et ses étapes, traduites dans
/// `assets/translations/{fr,ar}/help.json` (`help.topics.<id>`).
enum HelpTopic {
  // Questions fréquentes.
  pictogram(steps: 5),
  voice(steps: 5),
  therapist(steps: 5),
  pin(steps: 5),
  parentAccess(steps: 4),

  // Contrôle parental et accessibilité.
  homeCards(steps: 5),
  screenTime(steps: 6),
  timeUp(steps: 5),
  readability(steps: 5),
  soundAnimations(steps: 5),
  successFeedback(steps: 5),
  sharedDevice(steps: 6),

  // Données et famille.
  offline(steps: 4),
  backup(steps: 5),
  coParent(steps: 5),

  // Téléphone sans langue arabe.
  arabicVoice(steps: 6),
  arabicEngines(steps: 6),
  arabicEspeak(steps: 6),
  arabicKeyboard(steps: 5),
  arabicApp(steps: 5),
  arabicListen(steps: 4),
  arabicComputer(steps: 5),

  // Écrans complexes (bouton « ? »).
  routine(steps: 6),
  story(steps: 6),
  goals(steps: 5);

  const HelpTopic({required this.steps});

  /// Nombre d'étapes (`s1`, `s2`…) dans le fichier de traduction.
  final int steps;

  String get question => 'help.topics.$name.question'.tr();

  List<String> get stepTexts => [
    for (var i = 1; i <= steps; i++) 'help.topics.$name.s$i'.tr(),
  ];
}

/// Les sections de l'écran « Aide », dans l'ordre d'affichage
/// (`help.sections.<id>`).
enum HelpSection {
  faq([
    HelpTopic.pictogram,
    HelpTopic.voice,
    HelpTopic.therapist,
    HelpTopic.pin,
    HelpTopic.parentAccess,
  ]),
  control([
    HelpTopic.homeCards,
    HelpTopic.screenTime,
    HelpTopic.timeUp,
    HelpTopic.readability,
    HelpTopic.soundAnimations,
    HelpTopic.successFeedback,
    HelpTopic.sharedDevice,
  ]),
  family([HelpTopic.offline, HelpTopic.backup, HelpTopic.coParent]),
  arabic([
    HelpTopic.arabicVoice,
    HelpTopic.arabicEngines,
    HelpTopic.arabicEspeak,
    HelpTopic.arabicKeyboard,
    HelpTopic.arabicApp,
    HelpTopic.arabicListen,
    HelpTopic.arabicComputer,
  ]),
  screens([HelpTopic.routine, HelpTopic.story, HelpTopic.goals]);

  const HelpSection(this.topics);

  final List<HelpTopic> topics;

  String get title => 'help.sections.$name'.tr();
}
