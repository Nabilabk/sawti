import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../data/models/sensory_settings.dart';
import '../../data/pictograms_data.dart';
import 'settings_provider.dart';
import '../calm/calm_strategies.dart';

/// Écran où le parent adapte l'app à la sensibilité de son enfant.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Pictogramme utilisé pour l'aperçu en direct.
  static const String _previewImage = 'assets/pictograms/manger.png';

  /// Fait entendre le mot de l'aperçu avec la vitesse et le volume choisis.
  void _speakPreview(BuildContext context, WidgetRef ref) {
    final language = context.locale.languageCode;
    final pictogram = pictograms.firstWhere((p) => p.image == _previewImage);
    ref
        .read(ttsServiceProvider)
        .speak(
          language == 'ar' ? pictogram.labelAr : pictogram.labelFr,
          language,
        );
  }

  String _sizeLabel(TailleImages taille) => switch (taille) {
    TailleImages.petite => 'settings.size_small'.tr(),
    TailleImages.moyenne => 'settings.size_medium'.tr(),
    TailleImages.grande => 'settings.size_large'.tr(),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final strategies = ref.watch(calmStrategiesProvider);

    return Scaffold(
      appBar: AppBar(title: Text('settings.title'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SwitchListTile(
              title: Text('settings.sound'.tr()),
              value: settings.sonActive,
              onChanged: notifier.setSonActive,
            ),
            ListTile(
              title: Text('settings.volume'.tr()),
              subtitle: Slider(
                value: settings.volume,
                onChanged: settings.sonActive ? notifier.setVolume : null,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'settings.voice_speed'.tr(),
                style: textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<VitesseVoix>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: VitesseVoix.lente,
                  label: Text('settings.speed_slow'.tr()),
                ),
                ButtonSegment(
                  value: VitesseVoix.normale,
                  label: Text('settings.speed_normal'.tr()),
                ),
              ],
              selected: {settings.vitesseVoix},
              onSelectionChanged: (selection) =>
                  notifier.setVitesseVoix(selection.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text('settings.animations'.tr()),
              value: settings.animationsActives,
              onChanged: notifier.setAnimationsActives,
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'settings.image_size'.tr(),
                style: textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<TailleImages>(
              showSelectedIcon: false,
              segments: [
                for (final taille in TailleImages.values)
                  ButtonSegment(value: taille, label: Text(_sizeLabel(taille))),
              ],
              selected: {settings.tailleImages},
              onSelectionChanged: (selection) =>
                  notifier.setTailleImages(selection.first),
            ),
            SwitchListTile(
              title: Text('settings.high_contrast'.tr()),
              value: settings.contrasteEleve,
              onChanged: notifier.setContrasteEleve,
            ),
            SwitchListTile(
              title: Text('settings.dark_mode'.tr()),
              value: settings.modeSombre,
              onChanged: notifier.setModeSombre,
            ),
            SwitchListTile(
              title: Text('settings.mood_checkin'.tr()),
              value: settings.checkinHumeur,
              onChanged: notifier.setCheckinHumeur,
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'calm.thermo_strategies'.tr(),
                style: textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'calm.thermo_strategies_hint'.tr(),
                style: textTheme.bodyMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in CalmStrategy.parentChoices)
                    FilterChip(
                      avatar: SizedBox(
                        width: 24,
                        height: 24,
                        child: PictogramImage(s.picto),
                      ),
                      label: Text(s.label),
                      selected: strategies.contains(s),
                      onSelected: (on) => ref
                          .read(calmStrategiesProvider.notifier)
                          .toggle(s, on),
                    ),
                ],
              ),
            ),
            SwitchListTile(
              title: Text('settings.lock_mode'.tr()),
              subtitle: Text('settings.lock_mode_hint'.tr()),
              value: settings.modeVerrouille,
              onChanged: notifier.setModeVerrouille,
            ),
            const SizedBox(height: 24),
            Text(
              'settings.preview'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Center(
              child: Semantics(
                button: true,
                label: 'settings.preview_hint'.tr(),
                child: GestureDetector(
                  onTap: () => _speakPreview(context, ref),
                  child: AnimatedContainer(
                    // Si les animations sont coupées, le changement est instantané.
                    duration: settings.duration(
                      const Duration(milliseconds: 300),
                    ),
                    width: settings.tailleImages.pixels,
                    height: settings.tailleImages.pixels,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const PictogramImage(_previewImage),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'settings.preview_hint'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
