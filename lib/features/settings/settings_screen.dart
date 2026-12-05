import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/time_of_day.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/missing_voice_card.dart';
import '../../data/models/sensory_settings.dart';
import '../../data/pictograms_data.dart';
import '../calm/calm_strategies.dart';
import 'settings_provider.dart';

/// Écran où le parent adapte l'app à la sensibilité de son enfant. Les
/// réglages sont rangés en cartes : son et voix, affichage, enfant, coin
/// calme, et un aperçu en direct.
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
    final strategies = ref.watch(calmStrategiesProvider);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final muted = theme.colorScheme.outline;

    return Scaffold(
      appBar: AppBar(title: Text('settings.title'.tr())),
      body: SafeArea(
        child: Center(
          // Sur ordinateur, on garde une largeur confortable à lire.
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // --- Son et voix ---
                _Section(
                  icon: Icons.volume_up_rounded,
                  title: 'settings.section_sound'.tr(),
                  children: [
                    const MissingVoiceCard(
                      padding: EdgeInsets.only(bottom: 12),
                    ),
                    _SwitchRow(
                      title: 'settings.sound'.tr(),
                      value: settings.sonActive,
                      onChanged: notifier.setSonActive,
                    ),
                    _Label('settings.volume'.tr()),
                    Row(
                      children: [
                        Icon(Icons.volume_mute_rounded, color: muted),
                        Expanded(
                          child: Slider(
                            value: settings.volume,
                            onChanged: settings.sonActive
                                ? notifier.setVolume
                                : null,
                          ),
                        ),
                        Icon(Icons.volume_up_rounded, color: muted),
                      ],
                    ),
                    _Label('settings.voice_speed'.tr()),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<VitesseVoix>(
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
                    ),
                  ],
                ),

                // --- Affichage ---
                _Section(
                  icon: Icons.palette_outlined,
                  title: 'settings.section_display'.tr(),
                  children: [
                    _SwitchRow(
                      title: 'settings.animations'.tr(),
                      value: settings.animationsActives,
                      onChanged: notifier.setAnimationsActives,
                    ),
                    _SwitchRow(
                      title: 'settings.high_contrast'.tr(),
                      value: settings.contrasteEleve,
                      onChanged: notifier.setContrasteEleve,
                    ),
                    _Label('settings.image_size'.tr()),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<TailleImages>(
                        showSelectedIcon: false,
                        segments: [
                          for (final taille in TailleImages.values)
                            ButtonSegment(
                              value: taille,
                              label: Text(_sizeLabel(taille)),
                            ),
                        ],
                        selected: {settings.tailleImages},
                        onSelectionChanged: (selection) =>
                            notifier.setTailleImages(selection.first),
                      ),
                    ),
                    _Label('settings.theme_mode'.tr()),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ModeTheme>(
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
                    ),
                    // En automatique : les heures de passage, modifiables.
                    if (settings.modeTheme == ModeTheme.auto) ...[
                      const SizedBox(height: 4),
                      _TimeRow(
                        icon: Icons.wb_sunny_outlined,
                        title: 'settings.light_from'.tr(),
                        time: formatMinutes(settings.clairDe),
                        onTap: () => _pickTime(
                          context,
                          settings.clairDe,
                          notifier.setClairDe,
                        ),
                      ),
                      _TimeRow(
                        icon: Icons.nightlight_outlined,
                        title: 'settings.dark_from'.tr(),
                        time: formatMinutes(settings.sombreDe),
                        onTap: () => _pickTime(
                          context,
                          settings.sombreDe,
                          notifier.setSombreDe,
                        ),
                      ),
                    ],
                  ],
                ),

                // --- Pour l'enfant ---
                _Section(
                  icon: Icons.child_care_rounded,
                  title: 'settings.section_child'.tr(),
                  children: [
                    _SwitchRow(
                      title: 'settings.mood_checkin'.tr(),
                      value: settings.checkinHumeur,
                      onChanged: notifier.setCheckinHumeur,
                    ),
                    _SwitchRow(
                      title: 'settings.lock_mode'.tr(),
                      subtitle: 'settings.lock_mode_hint'.tr(),
                      value: settings.modeVerrouille,
                      onChanged: notifier.setModeVerrouille,
                    ),
                    _SwitchRow(
                      title: 'settings.write_tab'.tr(),
                      subtitle: 'settings.write_tab_hint'.tr(),
                      value: settings.ongletEcrire,
                      onChanged: notifier.setOngletEcrire,
                    ),
                  ],
                ),

                // --- Coin calme ---
                _Section(
                  icon: Icons.spa_outlined,
                  title: 'settings.section_calm'.tr(),
                  children: [
                    _Label('calm.thermo_strategies'.tr()),
                    Text(
                      'calm.thermo_strategies_hint'.tr(),
                      style: textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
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
                  ],
                ),

                // --- Aperçu en direct ---
                _Section(
                  icon: Icons.visibility_outlined,
                  title: 'settings.preview'.tr(),
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: Semantics(
                        button: true,
                        label: 'settings.preview_hint'.tr(),
                        child: GestureDetector(
                          onTap: () => _speakPreview(context, ref),
                          child: AnimatedContainer(
                            // Animations coupées : changement instantané.
                            duration: settings.duration(
                              const Duration(milliseconds: 300),
                            ),
                            width: settings.tailleImages.pixels,
                            height: settings.tailleImages.pixels,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: theme.colorScheme.primary,
                                width: 2,
                              ),
                            ),
                            child: const PictogramImage(_previewImage),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'settings.preview_hint'.tr(),
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Une carte de réglages : une icône dans un rond coloré, un titre, puis
/// son contenu.
class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 22, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Petit titre d'un réglage dans une carte.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// Un interrupteur sur toute la largeur de la carte.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Une heure modifiable (thème automatique).
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.icon,
    required this.title,
    required this.time,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          time,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: scheme.onPrimaryContainer),
        ),
      ),
      onTap: onTap,
    );
  }
}
