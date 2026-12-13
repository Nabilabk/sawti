import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/widgets/app_logo.dart';
import '../parent/auth_service.dart';
import '../parent/space/parent_space_widgets.dart';
import '../settings/settings_provider.dart';
import 'guided_tour.dart';
import 'help_topics.dart';

/// Écran « Aide » de l'espace parent : la visite guidée à revoir, puis les
/// questions fréquentes (FR/AR) et l'aide des écrans complexes, chaque
/// réponse en étapes numérotées. Tout est dans l'app : il marche hors
/// ligne.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key, this.open});

  /// Question ouverte à l'arrivée (depuis un bouton « ? »).
  final HelpTopic? open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isParent = ref.watch(userRoleProvider).value == UserRole.parent;

    return Scaffold(
      appBar: AppBar(title: Text('help.title'.tr())),
      body: ParentPage(
        children: [
          const Center(child: AppLogo(size: 48, withName: true)),
          const SizedBox(height: 16),
          Text(
            'help.intro'.tr(),
            style: ParentTheme.body(15, color: ParentColors.textMuted),
          ),
          if (isParent) ...[
            const SizedBox(height: 16),
            ParentCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const IconBadge(
                  icon: Icons.tour_outlined,
                  background: ParentColors.purpleSoft,
                  foreground: ParentColors.purple,
                ),
                title: Text('help.tourTile'.tr()),
                subtitle: Text('help.tourTileHint'.tr()),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  // La visite démarre dès que l'accueil du parent est au
                  // premier plan.
                  ref.read(tourRequestProvider.notifier).replay();
                  context.go(AppRoutes.parent);
                },
              ),
            ),
          ],
          for (final section in HelpSection.values) ...[
            const SizedBox(height: 24),
            Overline(section.title),
            const SizedBox(height: 8),
            _TopicList(topics: section.topics, open: open),
          ],
        ],
      ),
    );
  }
}

/// Une carte avec une question dépliable par sujet.
class _TopicList extends StatelessWidget {
  const _TopicList({required this.topics, this.open});

  final List<HelpTopic> topics;
  final HelpTopic? open;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final topic in topics) ...[
            if (topic != topics.first) const Divider(indent: 16, endIndent: 16),
            HelpTopicTile(topic: topic, initiallyExpanded: topic == open),
          ],
        ],
      ),
    );
  }
}

/// Une question qui se déplie sur ses étapes numérotées. Sans animation
/// si les animations sont coupées dans les réglages.
class HelpTopicTile extends ConsumerWidget {
  const HelpTopicTile({
    super.key,
    required this.topic,
    this.initiallyExpanded = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final HelpTopic topic;
  final bool initiallyExpanded;

  /// Marges du titre et des étapes (aucune dans la feuille « ? »).
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    return ExpansionTile(
      initiallyExpanded: initiallyExpanded,
      expansionAnimationStyle: animations ? null : AnimationStyle.noAnimation,
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: padding,
      childrenPadding: padding.copyWith(bottom: 16),
      title: Text(
        topic.question,
        style: ParentTheme.body(15, weight: FontWeight.w600),
      ),
      children: [HelpSteps(topic: topic)],
    );
  }
}

/// Les étapes d'un sujet : une pastille numérotée et une phrase courte.
class HelpSteps extends StatelessWidget {
  const HelpSteps({super.key, required this.topic});

  final HelpTopic topic;

  @override
  Widget build(BuildContext context) {
    final steps = topic.stepTexts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Grandit avec la taille du texte (125 / 150 %).
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: const EdgeInsets.all(4),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: ParentColors.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: ParentTheme.body(
                      13,
                      weight: FontWeight.w700,
                      color: ParentColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      steps[i],
                      style: ParentTheme.body(14.5, height: 1.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
