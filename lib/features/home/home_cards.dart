import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../data/models/home_layout.dart';

/// Ce qu'il faut pour afficher une carte de l'accueil : la clé de
/// traduction de son nom, son icône et l'écran qu'elle ouvre.
typedef HomeCardInfo = ({String labelKey, IconData icon, String route});

/// Utilisé par l'accueil enfant et par l'écran parent « Accueil de
/// l'enfant » : les deux montrent le même nom et la même icône.
HomeCardInfo homeCardInfo(HomeCard card) => switch (card) {
  HomeCard.communication => (
    labelKey: 'common.communicate',
    icon: Icons.record_voice_over_rounded,
    route: AppRoutes.communication,
  ),
  HomeCard.myDay => (
    labelKey: 'common.myDay',
    icon: Icons.wb_sunny_rounded,
    route: AppRoutes.schedule,
  ),
  HomeCard.games => (
    labelKey: 'games.title',
    icon: Icons.extension_rounded,
    route: AppRoutes.games,
  ),
  HomeCard.stories => (
    labelKey: 'stories.title',
    icon: Icons.menu_book_rounded,
    route: AppRoutes.stories,
  ),
  HomeCard.counting => (
    labelKey: 'games.counting.title',
    icon: Icons.onetwothree_rounded,
    route: AppRoutes.counting,
  ),
  HomeCard.letters => (
    labelKey: 'games.letters.title',
    icon: Icons.abc_rounded,
    route: AppRoutes.letters,
  ),
  HomeCard.myWeek => (
    labelKey: 'space.homeLayout.names.myWeek',
    icon: Icons.calendar_view_week_rounded,
    route: AppRoutes.myWeek,
  ),
  HomeCard.firstThen => (
    labelKey: 'space.homeLayout.names.firstThen',
    icon: Icons.view_column_rounded,
    route: AppRoutes.firstThen,
  ),
  HomeCard.choice => (
    labelKey: 'space.homeLayout.names.choice',
    icon: Icons.touch_app_rounded,
    route: AppRoutes.choice,
  ),
  HomeCard.drawing => (
    labelKey: 'drawing.title',
    icon: Icons.brush_rounded,
    route: AppRoutes.drawing,
  ),
  HomeCard.music => (
    labelKey: 'games.music.space',
    icon: Icons.music_note_rounded,
    route: AppRoutes.music,
  ),
};

/// Les couleurs d'une carte : fond pastel et icône.
typedef HomeCardColors = ({Color background, Color icon});

const HomeCardColors _blue = (
  background: Color(0xFFDCEBFA),
  icon: Color(0xFF4A86C5),
);
const HomeCardColors _yellow = (
  background: Color(0xFFFFF1C9),
  icon: Color(0xFFD99A00),
);
const HomeCardColors _green = (
  background: Color(0xFFDDF3DD),
  icon: Color(0xFF3E9A5A),
);
const HomeCardColors _pink = (
  background: Color(0xFFFBE1EA),
  icon: Color(0xFFC8577E),
);
const HomeCardColors _purple = (
  background: Color(0xFFEDE4FA),
  icon: Color(0xFF7E5BC2),
);

/// La couleur de chaque carte. Elle ne change pas quand le parent
/// réordonne les cartes : l'enfant la reconnaît à sa couleur. L'aperçu de
/// l'écran parent utilise les mêmes couleurs.
HomeCardColors homeCardColors(HomeCard card) => switch (card) {
  HomeCard.communication || HomeCard.letters => _blue,
  HomeCard.myDay || HomeCard.myWeek || HomeCard.music => _yellow,
  HomeCard.games || HomeCard.drawing => _green,
  HomeCard.stories || HomeCard.firstThen => _pink,
  HomeCard.counting || HomeCard.choice => _purple,
};
