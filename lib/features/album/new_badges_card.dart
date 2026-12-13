import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../data/repositories/badge_repository.dart';
import '../../data/seed/badges.dart';
import 'album_widgets.dart';

/// En haut du tableau de bord : les badges gagnés que le parent n'a pas
/// encore vus. Disparaît quand il ouvre l'album.
class NewBadgesCard extends ConsumerWidget {
  const NewBadgesCard({super.key, required this.childName});

  final String childName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = context.locale.languageCode;
    final fresh = [
      for (final badge in ref.watch(unseenBadgesProvider)) ?badgeById(badge.id),
    ];
    if (fresh.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ParentCard(
        onTap: () => context.push(AppRoutes.parentAlbum),
        child: Row(
          children: [
            BadgeMedal(badge: fresh.first, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'album.parent_new'.tr(args: [childName]),
                    style: ParentTheme.body(16, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [for (final badge in fresh) badge.name(language)]
                        .join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ParentTheme.body(14, color: ParentColors.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'album.parent_see'.tr(),
                    style: ParentTheme.body(
                      14,
                      weight: FontWeight.w600,
                      color: ParentColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
