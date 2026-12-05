import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/repositories/child_repository.dart';
import '../tts_service.dart';

/// Prévient le parent quand le téléphone n'a pas de voix dans la langue de
/// l'enfant (sinon l'app reste muette sans rien dire). Rien si la voix
/// existe, ou tant qu'on ne sait pas.
class MissingVoiceCard extends ConsumerWidget {
  const MissingVoiceCard({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language =
        ref.watch(selectedChildProvider.select((child) => child?.language)) ??
        context.locale.languageCode;
    final voice = ref.watch(voiceAvailableProvider(language));
    if (voice.value ?? true) return const SizedBox.shrink();

    return Padding(
      padding: padding,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ParentColors.amberSoft,
          borderRadius: BorderRadius.circular(ParentTheme.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.voice_over_off, color: ParentColors.amber),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'settings.no_voice_title_$language'.tr(),
                    style: ParentTheme.body(
                      15,
                      weight: FontWeight.w700,
                      color: ParentColors.text,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'settings.no_voice_hint'.tr(),
              style: ParentTheme.body(14, color: ParentColors.text),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: voice.isLoading
                  ? null
                  : () => ref.invalidate(voiceAvailableProvider(language)),
              icon: const Icon(Icons.refresh),
              label: Text('settings.no_voice_retry'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
