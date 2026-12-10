import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/sticker.dart';
import '../../data/repositories/badge_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/seed/stickers.dart';
import '../settings/settings_provider.dart';
import 'rewards_service.dart';

/// « Mes étoiles » : le total d'étoiles et la grille des autocollants.
/// Débloqués en couleur, verrouillés en gris.
class StarsScreen extends ConsumerWidget {
  const StarsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(totalStarsProvider);
    final service = ref.watch(rewardsServiceProvider);
    final language = context.locale.languageCode;
    final next = service.next(total);
    final badges = ref.watch(badgeProgressProvider);
    final earned = badges.where((badge) => badge.earned).length;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('rewards.title'.tr())),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: AppCard(
                child: Row(
                  children: [
                    Icon(Icons.star, size: 48, color: theme.colorScheme.primary),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'rewards.total'.tr(namedArgs: {'count': '$total'}),
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            next == null
                                ? 'rewards.all_done'.tr()
                                : 'rewards.next'.tr(namedArgs: {
                                    'count': '${service.starsToNext(total)}',
                                    'name': next.name(language),
                                  }),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: FilledButton.tonalIcon(
                onPressed: () => context.go(AppRoutes.album),
                icon: const Icon(Icons.photo_album_outlined, size: 28),
                label: Text(
                  badges.isEmpty
                      ? 'album.title'.tr()
                      : 'album.button'.tr(
                          args: ['$earned', '${badges.length}'],
                        ),
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: stickers.length,
                itemBuilder: (context, index) {
                  final sticker = stickers[index];
                  return _StickerTile(
                    sticker: sticker,
                    unlocked: total >= sticker.starsRequired,
                    language: language,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Matrice qui passe l'image en niveaux de gris (autocollant verrouillé).
const _greyscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
]);

class _StickerTile extends ConsumerStatefulWidget {
  const _StickerTile({
    required this.sticker,
    required this.unlocked,
    required this.language,
  });

  final Sticker sticker;
  final bool unlocked;
  final String language;

  @override
  ConsumerState<_StickerTile> createState() => _StickerTileState();
}

class _StickerTileState extends ConsumerState<_StickerTile> {
  bool _big = false;

  Future<void> _onTap() async {
    if (!widget.unlocked) return;
    final name = widget.sticker.name(widget.language);
    setState(() => _big = true);
    ref.read(ttsServiceProvider).speak(name, widget.language);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) setState(() => _big = false);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final name = widget.sticker.name(widget.language);

    Widget image = PictogramImage(widget.sticker.image);
    if (!widget.unlocked) {
      image = Opacity(
        opacity: 0.5,
        child: ColorFiltered(colorFilter: _greyscale, child: image),
      );
    }

    return Semantics(
      button: widget.unlocked,
      label: widget.unlocked
          ? name
          : 'rewards.locked'.tr(
              namedArgs: {'count': '${widget.sticker.starsRequired}'},
            ),
      child: AnimatedScale(
        // Animations coupées : le changement de taille est instantané.
        duration: settings.duration(const Duration(milliseconds: 400)),
        curve: Curves.easeInOut,
        scale: _big ? 1.2 : 1.0,
        child: AppCard(
          onTap: _onTap,
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Expanded(
                // Fond blanc : certaines images ont des contours noirs.
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: image,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.unlocked ? name : '${widget.sticker.starsRequired} ★',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}