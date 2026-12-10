/// Les cartes que l'enfant peut voir sur son accueil. Le coin calme n'en
/// fait pas partie : il reste le bouton flottant, présent sur tous les
/// écrans (même en pleine crise, et même si le parent masque des cartes).
enum HomeCard {
  communication,
  myDay,
  games,
  stories,
  counting,
  letters,
  myWeek,
  firstThen,
  choice,
  drawing,
  music,
}

/// Les préréglages proposés au parent dans « Accueil de l'enfant ».
enum HomePreset {
  beginner,
  intermediate,
  complete;

  /// Les cartes affichées par ce préréglage.
  Set<HomeCard> get cards => switch (this) {
    // 3 cartes : pour un enfant qui découvre l'app.
    HomePreset.beginner => const {
      HomeCard.communication,
      HomeCard.myDay,
      HomeCard.games,
    },
    // 6 cartes.
    HomePreset.intermediate => const {
      HomeCard.communication,
      HomeCard.myDay,
      HomeCard.games,
      HomeCard.stories,
      HomeCard.firstThen,
      HomeCard.choice,
    },
    // Toutes les cartes, y compris celles ajoutées plus tard dans l'app.
    HomePreset.complete => HomeCard.values.toSet(),
  };
}

/// Contrôle parental d'un espace : plage horaire d'accès, temps limite
/// par jour, et « débloqué après la routine ». Tout est facultatif.
class CardRule {
  const CardRule({
    this.from,
    this.to,
    this.dailyLimit,
    this.afterRoutine = false,
  });

  /// Plage horaire : de [from] à [to], en minutes depuis minuit.
  final int? from;
  final int? to;

  /// Temps limite par jour, en minutes.
  final int? dailyLimit;

  /// L'espace s'ouvre seulement quand la routine en cours est terminée.
  final bool afterRoutine;

  bool get hasHours => from != null && to != null;

  bool get isEmpty => !hasHours && dailyLimit == null && !afterRoutine;

  Map<String, dynamic> toMap() => {
    'de': from,
    'a': to,
    'limite': dailyLimit,
    'apresRoutine': afterRoutine,
  };

  factory CardRule.fromMap(Object? raw) {
    if (raw is! Map) return const CardRule();
    int? read(String key) => (raw[key] as num?)?.toInt();
    return CardRule(
      from: read('de'),
      to: read('a'),
      dailyLimit: read('limite'),
      afterRoutine: raw['apresRoutine'] == true,
    );
  }
}

/// L'accueil de l'enfant choisi par le parent : l'ordre des cartes, celles
/// qui sont masquées et le nombre de cartes par ligne. Champ
/// `profil.accueil` de l'enfant (Firestore, et Hive avec la fiche).
class HomeLayout {
  const HomeLayout({
    this.order = HomeCard.values,
    this.hidden = const {},
    this.perRow = 0,
    this.rules = const {},
    this.appLimit,
  });

  /// Toutes les cartes, dans l'ordre choisi.
  final List<HomeCard> order;

  /// Les cartes masquées.
  final Set<HomeCard> hidden;

  /// 2, 3 ou 4 cartes par ligne ; 0 = automatique (2 debout, 4 couché).
  final int perRow;

  /// Contrôle parental de chaque espace (voir [CardRule]).
  final Map<HomeCard, CardRule> rules;

  /// Temps limite par jour pour toute l'app, en minutes (`null` : aucun).
  final int? appLimit;

  /// La règle de [card] (vide s'il n'y en a pas).
  CardRule ruleOf(HomeCard card) => rules[card] ?? const CardRule();

  /// Les cartes affichées, dans l'ordre.
  List<HomeCard> get visible => [
    for (final card in order)
      if (!hidden.contains(card)) card,
  ];

  /// Le préréglage qui correspond exactement aux cartes affichées, ou
  /// `null` (choix personnalisé).
  HomePreset? get preset {
    final shown = visible.toSet();
    for (final preset in HomePreset.values) {
      if (shown.length == preset.cards.length &&
          shown.containsAll(preset.cards)) {
        return preset;
      }
    }
    return null;
  }

  HomeLayout copyWith({
    List<HomeCard>? order,
    Set<HomeCard>? hidden,
    int? perRow,
  }) {
    return HomeLayout(
      order: order ?? this.order,
      hidden: hidden ?? this.hidden,
      perRow: perRow ?? this.perRow,
      rules: rules,
      appLimit: appLimit,
    );
  }

  /// Change la règle de [card] (une règle vide est retirée).
  HomeLayout withRule(HomeCard card, CardRule rule) {
    return HomeLayout(
      order: order,
      hidden: hidden,
      perRow: perRow,
      rules: {
        for (final entry in rules.entries)
          if (entry.key != card) entry.key: entry.value,
        if (!rule.isEmpty) card: rule,
      },
      appLimit: appLimit,
    );
  }

  /// Change le temps limite de toute l'app (`null` : aucun).
  HomeLayout withAppLimit(int? minutes) {
    return HomeLayout(
      order: order,
      hidden: hidden,
      perRow: perRow,
      rules: rules,
      appLimit: minutes,
    );
  }

  /// Affiche ([shown] vrai) ou masque [card].
  HomeLayout toggle(HomeCard card, bool shown) {
    return copyWith(
      hidden: shown ? ({...hidden}..remove(card)) : {...hidden, card},
    );
  }

  /// Applique un préréglage : seules ses cartes restent affichées (l'ordre
  /// ne change pas).
  HomeLayout withPreset(HomePreset preset) {
    return copyWith(
      hidden: {
        for (final card in HomeCard.values)
          if (!preset.cards.contains(card)) card,
      },
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ordre': [for (final card in order) card.name],
      'masquees': [for (final card in hidden) card.name],
      'parLigne': perRow,
      'regles': {
        for (final entry in rules.entries) entry.key.name: entry.value.toMap(),
      },
      'limiteApp': appLimit,
    };
  }

  /// Lit `profil.accueil`. Les ids inconnus sont ignorés, et une carte
  /// ajoutée plus tard dans l'app (absente de l'ordre enregistré) arrive
  /// à la fin, affichée.
  factory HomeLayout.fromMap(Object? raw) {
    if (raw is! Map) return const HomeLayout();
    final byName = {for (final card in HomeCard.values) card.name: card};

    final order = <HomeCard>[];
    final rawOrder = raw['ordre'];
    if (rawOrder is List) {
      for (final name in rawOrder) {
        final card = byName[name];
        if (card != null && !order.contains(card)) order.add(card);
      }
    }
    for (final card in HomeCard.values) {
      if (!order.contains(card)) order.add(card);
    }

    final hidden = <HomeCard>{};
    final rawHidden = raw['masquees'];
    if (rawHidden is List) {
      for (final name in rawHidden) {
        final card = byName[name];
        if (card != null) hidden.add(card);
      }
    }
    // Jamais toutes les cartes masquées : l'accueil serait vide.
    if (hidden.length == HomeCard.values.length) hidden.clear();

    final rules = <HomeCard, CardRule>{};
    final rawRules = raw['regles'];
    if (rawRules is Map) {
      for (final entry in rawRules.entries) {
        final card = byName[entry.key];
        final rule = CardRule.fromMap(entry.value);
        if (card != null && !rule.isEmpty) rules[card] = rule;
      }
    }

    final perRow = (raw['parLigne'] as num?)?.toInt() ?? 0;
    final appLimit = (raw['limiteApp'] as num?)?.toInt();
    return HomeLayout(
      order: List.unmodifiable(order),
      hidden: Set.unmodifiable(hidden),
      perRow: const [2, 3, 4].contains(perRow) ? perRow : 0,
      rules: Map.unmodifiable(rules),
      appLimit: appLimit != null && appLimit > 0 ? appLimit : null,
    );
  }
}
