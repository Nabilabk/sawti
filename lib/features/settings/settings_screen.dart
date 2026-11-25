import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/time_of_day.dart';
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

  /// Horloge (format 24 h) pour choisir une heure, en minutes depuis minuit.
  Future<void> _pickTime(
    BuildContext context,
    int minutes,
    void Function(int) onPicked,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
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
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'settings.theme_mode'.tr(),
                style: textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<ModeTheme>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ModeTheme.auto,
                  icon: const Icon(Icons.brightness_auto),
                  label: Text('settings.theme_auto'.tr()),
                ),
                ButtonSegment(
                  value: ModeTheme.clair,
                  icon: const Icon(Icons.light_mode),
                  label: Text('settings.theme_light'.tr()),
                ),
                ButtonSegment(
                  value: ModeTheme.sombre,
                  icon: const Icon(Icons.dark_mode),
                  label: Text('settings.theme_dark'.tr()),
                ),
              ],
              selected: {settings.modeTheme},
              onSelectionChanged: (selection) =>
                  notifier.setModeTheme(selection.first),
            ),
            // En automatique : les heures de passage, modifiables.
            if (settings.modeTheme == ModeTheme.auto) ...[
              ListTile(
                leading: const Icon(Icons.wb_sunny_outlined),
                title: Text('settings.light_from'.tr()),
                trailing: Text(
                  formatMinutes(settings.clairDe),
                  style: textTheme.titleMedium,
                ),
                onTap: () =>
                    _pickTime(context, settings.clairDe, notifier.setClairDe),
              ),
              ListTile(
                leading: const Icon(Icons.nightlight_outlined),
                title: Text('settings.dark_from'.tr()),
                trailing: Text(
                  formatMinutes(settings.sombreDe),
                  style: textTheme.titleMedium,
                ),
                onTap: () =>
                    _pickTime(context, settings.sombreDe, notifier.setSombreDe),
              ),
            ],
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
