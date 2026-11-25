import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/repositories/child_repository.dart';
import '../games/game_progress_store.dart';
import '../games/game_type.dart';
import '../games/games_menu_screen.dart';
import 'counting.dart';

/// L'espace « J'apprends à compter » : « Découvrir » les nombres de 1 à
/// 20, puis 3 jeux à 3 niveaux (« Combien ? », « Montre-moi », « Remplis
/// le panier »).
class CountingSpaceScreen extends ConsumerWidget {
  const CountingSpaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = Text('games.counting.title'.tr());
    if (ref.watch(selectedChildProvider) == null) {
      return Scaffold(
        appBar: AppBar(title: title),
        body: SafeArea(
          child: ref.watch(childrenProvider).isLoading
              ? const LoadingView()
              : EmptyState(message: 'games.no_child'.tr()),
        ),
      );
    }

    final store = ref.watch(gameProgressStoreProvider);
    final childId = ref.watch(playingChildIdProvider);
    final item = ref.watch(countItemProvider);

    final cards = <Widget>[
      _DiscoverCard(
        item: item,
        onTap: () => context.go(AppRoutes.countingDiscover),
      ),
      for (final game in GameType.countingGames)
        GameMenuCard(
          game: game,
          level: store.level(childId, game),
          coverWidget: _Cover(game: game, item: item),
          onPlay: (level) => context.go(AppRoutes.playCounting(game, level)),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go(AppRoutes.home)),
        title: title,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 500
                ? 2
                : 1;
            return GridView.count(
              padding: const EdgeInsets.all(24),
              crossAxisCount: columns,
              mainAxisSpacing: 24,
              crossAxisSpacing: 24,
              childAspectRatio: columns == 1 ? 1.25 : 0.85,
              children: cards,
            );
          },
        ),
      ),
    );
  }
}

/// La carte « Découvrir » : un grand 3 et trois objets.
class _DiscoverCard extends StatelessWidget {
  const _DiscoverCard({required this.item, required this.onTap});

  final CountItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          child: Text(
                            '3',
                            style: theme.textTheme.displayLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: ObjectGroup(count: 3, item: item),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'games.counting.discover'.tr(),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              // Même hauteur que les boutons de niveau des jeux.
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}

/// L'image de chaque jeu de compter.
class _Cover extends StatelessWidget {
  const _Cover({required this.game, required this.item});

  final GameType game;
  final CountItem item;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return switch (game) {
      GameType.basket => Stack(
        alignment: Alignment.center,
        children: [
          FittedBox(
            child: Icon(
              Icons.shopping_basket_rounded,
              color: const Color(0xFFB98A4C).withValues(alpha: 0.35),
            ),
          ),
          FractionallySizedBox(
            widthFactor: 0.6,
            heightFactor: 0.4,
            child: ObjectGroup(count: 2, item: item),
          ),
        ],
      ),
      GameType.showMe => Row(
        children: [
          Expanded(
            child: FittedBox(
              child: Icon(Icons.touch_app_rounded, color: primary),
            ),
          ),
          Expanded(flex: 2, child: ObjectGroup(count: 4, item: item)),
        ],
      ),
      _ => Row(
        children: [
          Expanded(flex: 2, child: ObjectGroup(count: 5, item: item)),
          Expanded(
            child: FittedBox(
              child: Icon(Icons.question_mark_rounded, color: primary),
            ),
          ),
        ],
      ),
    };
  }
}
