import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/scanning.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/repositories/child_repository.dart';
import '../counting/train_widgets.dart';
import 'train_page.dart';

/// « Tableaux » sur l'accueil enfant : « D'abord / Ensuite » et
/// « Je choisis », au style de la gare des nombres.
class BoardsScreen extends ConsumerWidget {
  const BoardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Parent pas connecté : comme les autres espaces.
    if (ref.watch(selectedChildProvider) == null) {
      return TrainPage(
        title: 'boards.title'.tr(),
        child: ref.watch(childrenProvider).isLoading
            ? const LoadingView()
            : EmptyState(
                message: 'boards.no_child'.tr(),
                icon: Icons.dashboard_customize_rounded,
              ),
      );
    }
    final cards = [
      _BoardCard(
        title: 'boards.first_then'.tr(),
        subtitle: 'boards.first_then_hint'.tr(),
        tint: const Color(0xFFFFF1C9),
        accent: TrainColors.amber,
        icon: Icons.looks_two_rounded,
        onTap: () => context.go(AppRoutes.firstThen),
      ),
      _BoardCard(
        title: 'boards.choice'.tr(),
        subtitle: 'boards.choice_hint'.tr(),
        tint: const Color(0xFFDDF3DD),
        accent: const Color(0xFF3E9A5A),
        icon: Icons.touch_app_rounded,
        onTap: () => context.go(AppRoutes.choice),
      ),
    ];
    return TrainPage(
      title: 'boards.title'.tr(),
      bubble: 'boards.welcome'.tr(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        children: [
          for (final card in cards) ...[card, const SizedBox(height: 16)],
        ],
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.accent,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color tint;
  final Color accent;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ScanTarget(onSelect: onTap, radius: 26, child: _card(theme));
  }

  Widget _card(ThemeData theme) {
    return PopOnTap(
      scale: 1.03,
      child: Container(
        decoration: trainCard(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(icon, size: 56, color: accent),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: TrainColors.ink,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFF4E5B66),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
