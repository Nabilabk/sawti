/// Un contact à appeler en cas d'urgence.
class EmergencyContact {
  const EmergencyContact({this.name = '', this.relation = '', this.phone = ''});

  final String name;

  /// « Maman », « Papa », « Grand-mère »...
  final String relation;
  final String phone;

  bool get isEmpty => name.trim().isEmpty && phone.trim().isEmpty;

  /// Le numéro sans espaces ni tirets, pour l'appel (`tel:`).
  String get dialable => phone.replaceAll(RegExp(r'[^0-9+]'), '');

  Map<String, dynamic> toMap() => {
    'nom': name,
    'lien': relation,
    'telephone': phone,
  };

  factory EmergencyContact.fromMap(Object? raw) {
    if (raw is! Map) return const EmergencyContact();
    return EmergencyContact(
      name: raw['nom'] as String? ?? '',
      relation: raw['lien'] as String? ?? '',
      phone: raw['telephone'] as String? ?? '',
    );
  }
}

/// Fiche d'urgence de l'enfant, lue par un adulte qui ne le connaît pas
/// (enseignant, secouriste, policier). Elle répond d'abord à « comment
/// l'aider ? », puis « qui appeler ? », « que savoir sur sa santé ? » et
/// « comment communique-t-il ? ».
///
/// La plupart des réponses sont des cases à cocher : le parent la remplit
/// vite, et la carte les affiche en français ET en arabe (textes dans
/// `emergency.json`, section `card`). Les textes libres restent dans la
/// langue du parent.
///
/// Document `children/{id}/urgence/fiche` : mêmes règles de sécurité que
/// les autres données de l'enfant, jamais partagé dans la bibliothèque.
/// Le prénom, l'âge et la photo viennent de la fiche enfant.
class EmergencyCard {
  const EmergencyCard({
    this.speech = '',
    this.languages = const [],
    this.otherLanguage = '',
    this.tools = const [],
    this.communication = '',
    this.help = const [],
    this.sensitive = const [],
    this.triggers = '',
    this.calms = '',
    this.allergies = '',
    this.medications = '',
    this.medical = '',
    this.contacts = const [],
    this.updatedAt,
  });

  /// Nombre maximal de contacts (la carte imprimée en montre 3).
  static const int maxContacts = 3;

  /// Est-ce que l'enfant parle ? (`speech_<clé>`).
  static const List<String> speechOptions = [
    'speaks',
    'few_words',
    'no_speech',
  ];

  /// Langues comprises (`lang_<clé>`).
  static const List<String> languageOptions = [
    'fr',
    'ar',
    'darija',
    'amazigh',
    'en',
  ];

  /// Moyens de communication (`tool_<clé>`).
  static const List<String> toolOptions = [
    'pictograms',
    'tablet',
    'signs',
    'gestures',
    'writing',
  ];

  /// Comment l'aider (`help_<clé>`) : ce qu'un adulte doit savoir en
  /// premier.
  static const List<String> helpOptions = [
    'calm_voice',
    'wait',
    'pictures',
    'no_touch',
    'no_name',
    'runs_away',
    'pain',
    'no_danger',
  ];

  /// Ce qui le gêne (`sense_<clé>`).
  static const List<String> sensitiveOptions = [
    'noise',
    'light',
    'crowd',
    'touch',
    'smells',
    'change',
  ];

  /// Clé de [speechOptions], ou vide.
  final String speech;

  /// Clés de [languageOptions].
  final List<String> languages;

  /// Une autre langue comprise (texte libre).
  final String otherLanguage;

  /// Clés de [toolOptions].
  final List<String> tools;

  /// Précisions sur la communication : « Montre du doigt ce qu'il veut ».
  final String communication;

  /// Clés de [helpOptions].
  final List<String> help;

  /// Clés de [sensitiveOptions].
  final List<String> sensitive;

  /// Ce qui le met en crise (texte libre).
  final String triggers;

  /// Ce qui le calme (texte libre).
  final String calms;
  final String allergies;
  final String medications;

  /// Autres soins importants : épilepsie, asthme, diabète...
  final String medical;
  final List<EmergencyContact> contacts;
  final DateTime? updatedAt;

  /// Vrai si le parent n'a encore rien rempli.
  bool get isEmpty =>
      speech.isEmpty &&
      languages.isEmpty &&
      otherLanguage.trim().isEmpty &&
      tools.isEmpty &&
      communication.trim().isEmpty &&
      help.isEmpty &&
      sensitive.isEmpty &&
      triggers.trim().isEmpty &&
      calms.trim().isEmpty &&
      !hasHealth &&
      contacts.every((c) => c.isEmpty);

  /// Vrai s'il y a une information de santé (affichée en rouge).
  bool get hasHealth =>
      allergies.trim().isNotEmpty ||
      medications.trim().isNotEmpty ||
      medical.trim().isNotEmpty;

  /// Vrai s'il y a quelque chose sur la communication.
  bool get hasCommunication =>
      speech.isNotEmpty ||
      languages.isNotEmpty ||
      otherLanguage.trim().isNotEmpty ||
      tools.isNotEmpty ||
      communication.trim().isNotEmpty;

  /// Les contacts remplis.
  List<EmergencyContact> get filledContacts => [
    for (final contact in contacts)
      if (!contact.isEmpty) contact,
  ];

  EmergencyCard copyWith({
    String? speech,
    List<String>? languages,
    String? otherLanguage,
    List<String>? tools,
    String? communication,
    List<String>? help,
    List<String>? sensitive,
    String? triggers,
    String? calms,
    String? allergies,
    String? medications,
    String? medical,
    List<EmergencyContact>? contacts,
    DateTime? updatedAt,
  }) {
    return EmergencyCard(
      speech: speech ?? this.speech,
      languages: languages ?? this.languages,
      otherLanguage: otherLanguage ?? this.otherLanguage,
      tools: tools ?? this.tools,
      communication: communication ?? this.communication,
      help: help ?? this.help,
      sensitive: sensitive ?? this.sensitive,
      triggers: triggers ?? this.triggers,
      calms: calms ?? this.calms,
      allergies: allergies ?? this.allergies,
      medications: medications ?? this.medications,
      medical: medical ?? this.medical,
      contacts: contacts ?? this.contacts,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'parole': speech,
    'comprend': languages,
    'autreLangue': otherLanguage,
    'outils': tools,
    'communication': communication,
    'aide': help,
    'sensible': sensitive,
    'crise': triggers,
    'calme': calms,
    'allergies': allergies,
    'medicaments': medications,
    'soins': medical,
    'contacts': [
      for (final contact in filledContacts.take(maxContacts)) contact.toMap(),
    ],
    'modifieLe': (updatedAt ?? DateTime.now()).toIso8601String(),
  };

  /// Garde seulement les clés connues, dans l'ordre de [options].
  static List<String> _keys(Object? raw, List<String> options) {
    if (raw is! List) return const [];
    return [
      for (final option in options)
        if (raw.contains(option)) option,
    ];
  }

  factory EmergencyCard.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const EmergencyCard();
    final contacts = map['contacts'];
    final speech = map['parole'] as String? ?? '';
    return EmergencyCard(
      speech: speechOptions.contains(speech) ? speech : '',
      languages: _keys(map['comprend'], languageOptions),
      // Première version de la fiche : la langue était un texte libre.
      otherLanguage:
          map['autreLangue'] as String? ?? map['langues'] as String? ?? '',
      tools: _keys(map['outils'], toolOptions),
      communication: map['communication'] as String? ?? '',
      help: _keys(map['aide'], helpOptions),
      sensitive: _keys(map['sensible'], sensitiveOptions),
      triggers: map['crise'] as String? ?? '',
      calms: map['calme'] as String? ?? '',
      allergies: map['allergies'] as String? ?? '',
      medications: map['medicaments'] as String? ?? '',
      medical: map['soins'] as String? ?? '',
      contacts: [
        if (contacts is List)
          for (final raw in contacts.take(maxContacts))
            EmergencyContact.fromMap(raw),
      ],
      updatedAt: DateTime.tryParse(map['modifieLe'] as String? ?? ''),
    );
  }
}
