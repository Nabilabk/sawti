import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../settings/settings_provider.dart';
import '../../core/widgets/pop_on_tap.dart';

/// Une case du tableau : l'image et le mot. Un appui fait entendre la voix
/// enregistrée par le parent si elle existe, sinon la synthèse vocale.
/// Réglage « Pictogrammes seuls » : le mot n'est pas écrit (il reste dit
/// par la voix et lu par TalkBack).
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
    final settings = ref.watch(settingsProvider);
    final size = settings.tailleImages.pixels;

    return Semantics(
      button: true,
      label: label,
      child: PopOnTap(
        child: Card(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              ref.read(voicePlayerProvider).speakPictogram(pictogram, language);
              onTap?.call();
            },
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  SizedBox(
                    width: size,
                    height: size,
                    // Gère à la fois les assets/ (pictogrammes de base) et
                    // les photos du parent (data:...;base64,...).
                    child: PictogramImage(pictogram.image),
                  ),
                  if (!settings.pictosSeuls) ...[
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
