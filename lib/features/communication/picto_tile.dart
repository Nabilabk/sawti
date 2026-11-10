import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../settings/settings_provider.dart';

import '../../app/theme.dart';
import '../../core/tts_service.dart';
import '../../data/models/pictogram.dart';

/// Une case du tableau : l'image et le mot. Un appui fait lire le mot.
class PictoTile extends ConsumerWidget {
  const PictoTile({
    super.key,
    required this.pictogram,
    required this.language,
    this.onTap,
  });

  final Pictogram pictogram;

  /// `fr` ou `ar`.
  final String language;

  /// Action en plus de la voix (par exemple ajouter à la phrase).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = language == 'ar' ? pictogram.labelAr : pictogram.labelFr;
    final size = ref.watch(settingsProvider).tailleImages.pixels;

    return Semantics(
      button: true,
      label: label,
      child: Card(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            ref.read(ttsServiceProvider).speak(label, language);
            onTap?.call();
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: Image.asset(
                    pictogram.image,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.image_not_supported_outlined,
                      size: 48,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppTheme.text
                            : null,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}