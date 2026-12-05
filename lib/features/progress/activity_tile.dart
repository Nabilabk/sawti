import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../app/parent_theme.dart';
import '../../data/models/progress.dart';
import 'progress_labels.dart';

/// Une activité terminée (routine, jeu ou histoire) : icône, nom, date et
/// étoiles.
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity});

  final Progress activity;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final details = [
      DateFormat.MMMEd(locale).add_Hm().format(activity.date),
      if (activity.isGame)
        'progress.scoreOutOf10'.tr(args: ['${activity.score}'])
      else if (activity.durationSeconds > 0)
        durationLabel(Duration(seconds: activity.durationSeconds)),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          activity.isCounting
              ? const IconBadge(icon: Icons.onetwothree_rounded)
              : activity.isLetters
              ? const IconBadge(icon: Icons.abc_rounded)
              : activity.isGame
              ? const IconBadge(icon: Icons.extension_outlined)
              : activity.isBonus
              ? const IconBadge(
                  icon: Icons.emoji_events_outlined,
                  background: ParentColors.greenSoft,
                  foreground: ParentColors.green,
                )
              : activity.isStory
              ? const IconBadge(icon: Icons.menu_book_outlined)
              : activity.isDrawing
              ? const IconBadge(
                  icon: Icons.brush_outlined,
                  background: ParentColors.purpleSoft,
                  foreground: ParentColors.purple,
                )
              : const IconBadge(
                  icon: Icons.wb_sunny_outlined,
                  background: ParentColors.amberSoft,
                  foreground: ParentColors.amber,
                ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activityLabel(activity),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(15, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StarRow(stars: activity.stars),
        ],
      ),
    );
  }
}

/// Trois étoiles, pleines ou vides.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 16});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'space.starsOutOf3'.tr(args: ['$stars']),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              Icons.star_rounded,
              size: size,
              color: i < stars ? ParentColors.star : ParentColors.border,
            ),
        ],
      ),
    );
  }
}

/// Une liste d'activités dans une carte, avec des séparateurs.
class ActivityList extends StatelessWidget {
  const ActivityList({
    super.key,
    required this.activities,
    required this.emptyText,
  });

  final List<Progress> activities;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: EdgeInsets.zero,
      child: activities.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                emptyText,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          : Column(
              children: [
                for (final (index, activity) in activities.indexed) ...[
                  if (index > 0)
                    const Divider(indent: 16, endIndent: 16, height: 1),
                  ActivityTile(activity: activity),
                ],
              ],
            ),
    );
  }
}
