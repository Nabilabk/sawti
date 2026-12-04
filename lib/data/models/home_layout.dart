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

/// L'accueil de l'enfant choisi par le parent : l'ordre des cartes, celles
/// qui sont masquées et le nombre de cartes par ligne. Champ
/// `profil.accueil` de l'enfant (Firestore, et Hive avec la fiche).
class HomeLayout {
  const HomeLayout({
    this.order = HomeCard.values,
    this.hidden = const {},
    this.perRow = 0,
  });

  /// Toutes les cartes, dans l'ordre choisi.
  final List<HomeCard> order;

  /// Les cartes masquées.
  final Set<HomeCard> hidden;

  /// 2, 3 ou 4 cartes par ligne ; 0 = automatique (2 debout, 4 couché).
  final int perRow;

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

    final perRow = (raw['parLigne'] as num?)?.toInt() ?? 0;
    return HomeLayout(
      order: List.unmodifiable(order),
      hidden: Set.unmodifiable(hidden),
      perRow: const [2, 3, 4].contains(perRow) ? perRow : 0,
    );
  }
}
