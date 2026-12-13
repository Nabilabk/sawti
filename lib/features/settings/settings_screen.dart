import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../app/theme.dart';
import '../../core/feedback_service.dart';
import '../../core/pictogram_image.dart';
import '../../core/time_of_day.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/missing_voice_card.dart';
import '../../data/models/child.dart';
import '../../data/models/sensory_settings.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/pictograms_data.dart';
import '../calm/calm_strategies.dart';
import '../help/help_button.dart';
import '../help/help_topics.dart';
import '../parent/voice_recorder_sheet.dart';
import '../profile/picture_code.dart';
import 'scan_speed_picker.dart';
import 'settings_provider.dart';

/// Écran où le parent adapte l'app à la sensibilité de son enfant. Les
/// réglages sont rangés en cartes : son et voix, affichage, lecture,
/// enfant, coin calme, et un aperçu en direct.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Pictogramme utilisé pour l'aperçu en direct.
  static const String _previewImage = 'assets/pictograms/manger.webp';

  /// Le mot du pictogramme de l'aperçu, dans la langue affichée.
  String _previewLabel(BuildContext context) {
    final pictogram = pictograms.firstWhere((p) => p.image == _previewImage);
    return context.locale.languageCode == 'ar'
        ? pictogram.labelAr
        : pictogram.labelFr;
  }

  /// Fait entendre le mot de l'aperçu avec la vitesse et le volume choisis.
  void _speakPreview(BuildContext context, WidgetRef ref) {
    ref
        .read(ttsServiceProvider)
        .speak(_previewLabel(context), context.locale.languageCode);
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
    // Grand texte (125 %, 150 % ou téléphone) : les choix des boutons
    // segmentés passent les uns sous les autres, sinon ils débordent.
    final segmentsAxis = MediaQuery.textScalerOf(context).scale(10) > 11
        ? Axis.vertical
        : Axis.horizontal;

    return Scaffold(
      appBar: AppBar(
        title: Text('settings.title'.tr()),
        actions: const [
          HelpButton(
            topic: HelpTopic.readability,
            related: [
              HelpTopic.successFeedback,
              HelpTopic.soundAnimations,
              HelpTopic.sharedDevice,
            ],
          ),
        ],
      ),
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
                            label: 'settings.volume'.tr(),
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
                        direction: segmentsAxis,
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

                // --- Retours de réussite ---
                const _FeedbackSection(),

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
                        direction: segmentsAxis,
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
                        direction: segmentsAxis,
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

                // --- Lecture (accessibilité du texte) ---
                _Section(
                  icon: Icons.text_fields_rounded,
                  title: 'settings.section_reading'.tr(),
                  children: [
                    _SwitchRow(
                      title: 'settings.easy_font'.tr(),
                      subtitle: 'settings.easy_font_hint'.tr(),
                      value: settings.policeFacile,
                      onChanged: notifier.setPoliceFacile,
                    ),
                    _Label('settings.text_size'.tr()),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<TailleTexte>(
                        showSelectedIcon: false,
                        direction: segmentsAxis,
                        segments: [
                          for (final taille in TailleTexte.values)
                            ButtonSegment(
                              value: taille,
                              // « 100 % », « 125 % », « 150 % ».
                              label: Text(
                                'settings.text_size_value'.tr(
                                  args: ['${(taille.facteur * 100).round()}'],
                                ),
                              ),
                            ),
                        ],
                        selected: {settings.tailleTexte},
                        onSelectionChanged: (selection) =>
                            notifier.setTailleTexte(selection.first),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'settings.text_size_hint'.tr(),
                      style: textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 4),
                    _SwitchRow(
                      title: 'settings.pictos_only'.tr(),
                      subtitle: 'settings.pictos_only_hint'.tr(),
                      value: settings.pictosSeuls,
                      onChanged: notifier.setPictosSeuls,
                    ),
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
                    _SwitchRow(
                      title: 'settings.shared_device'.tr(),
                      subtitle: 'settings.shared_device_hint'.tr(),
                      value: settings.appareilPartage,
                      onChanged: notifier.setAppareilPartage,
                    ),
                    if (settings.appareilPartage) const _ChildSwitchSection(),
                    _SwitchRow(
                      title: 'settings.mirror_camera'.tr(),
                      subtitle: 'settings.mirror_camera_hint'.tr(),
                      value: settings.cameraMiroir,
                      onChanged: notifier.setCameraMiroir,
                    ),
                    const SizedBox(height: 8),
                    _Label('settings.mascot'.tr()),
                    Text(
                      'settings.mascot_hint'.tr(),
                      style: textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 10),
                    _Choices<Mascotte>(
                      choices: [
                        for (final mascot in Mascotte.values)
                          (
                            mascot,
                            mascot == Mascotte.aucune
                                ? Icons.block_rounded
                                : Icons.pets_rounded,
                            'settings.mascots.${mascot.name}'.tr(),
                          ),
                      ],
                      selected: settings.mascotte,
                      enabled: true,
                      onSelected: notifier.setMascotte,
                    ),
                  ],
                ),

                // --- Accès par balayage ---
                _Section(
                  icon: Icons.highlight_alt_rounded,
                  title: 'settings.section_access'.tr(),
                  children: [
                    _SwitchRow(
                      title: 'settings.scanning'.tr(),
                      subtitle: 'settings.scanning_hint'.tr(),
                      value: settings.balayage,
                      onChanged: notifier.setBalayage,
                    ),
                    if (settings.balayage) ...[
                      _Label('settings.scanning_speed'.tr()),
                      ScanSpeedPicker(
                        value: settings.vitesseBalayage,
                        onChanged: notifier.setVitesseBalayage,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'settings.scanning_where'.tr(),
                        style: textTheme.bodyMedium?.copyWith(color: muted),
                      ),
                    ],
                  ],
                ),

                // --- Repos : écran de veille et « Bonne nuit » ---
                _Section(
                  icon: Icons.bedtime_outlined,
                  title: 'settings.section_rest'.tr(),
                  children: [
                    _SwitchRow(
                      title: 'settings.screensaver'.tr(),
                      subtitle: 'settings.screensaver_hint'.tr(),
                      value: settings.ecranVeille,
                      onChanged: notifier.setEcranVeille,
                    ),
                    _SwitchRow(
                      title: 'settings.bedtime'.tr(),
                      subtitle: 'settings.bedtime_hint'.tr(),
                      value: settings.bonneNuit,
                      onChanged: notifier.setBonneNuit,
                    ),
                    if (settings.bonneNuit)
                      _TimeRow(
                        icon: Icons.nightlight_round,
                        title: 'settings.bedtime_time'.tr(),
                        time: formatMinutes(settings.heureCoucher),
                        onTap: () => _pickTime(
                          context,
                          settings.heureCoucher,
                          notifier.setHeureCoucher,
                        ),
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
                            width: settings.tailleImages.pixels + 16,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: theme.colorScheme.primary,
                                width: 2,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox.square(
                                  dimension: settings.tailleImages.pixels,
                                  child: const PictogramImage(_previewImage),
                                ),
                                // Montre l'effet de la police, de la taille
                                // du texte et de « Pictogrammes seuls ».
                                if (!settings.pictosSeuls) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    _previewLabel(context),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: textTheme.titleSmall?.copyWith(
                                      color: AppTheme.text,
                                    ),
                                  ),
                                ],
                              ],
                            ),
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
            // Le titre de la carte est annoncé comme un titre par TalkBack.
            Semantics(
              header: true,
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: 22,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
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
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Retours de réussite : son (clochette, applaudissements, son importé ou
/// aucun), phrase d'encouragement (« Bravo », « Super » ou la phrase du
/// parent, enregistrée ou importée) et vibration légère. Joués par
/// [FeedbackService] ; « Essayer la réussite » fait tout entendre.
class _FeedbackSection extends ConsumerWidget {
  const _FeedbackSection();

  static String _importMessage(AudioImportError error, AudioLimits limits) =>
      switch (error) {
        AudioImportError.tooLarge => 'settings.import_too_large'.tr(
          args: ['${limits.maxBytes ~/ 1024}'],
        ),
        AudioImportError.tooLong => 'settings.import_too_long'.tr(
          args: ['${limits.maxDuration.inSeconds}'],
        ),
        AudioImportError.unreadable => 'settings.import_error'.tr(),
      };

  /// Importe un fichier audio de l'ordinateur ou du téléphone.
  Future<void> _import(
    BuildContext context,
    WidgetRef ref,
    NotifierProvider<StoredAudioNotifier, StoredAudio> provider,
    AudioLimits limits,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    void show(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      final audio = await FeedbackService.pickAudio(limits);
      if (audio == null) return;
      await ref.read(provider.notifier).save(audio.data, name: audio.name);
      show('settings.imported'.tr());
    } on AudioImportException catch (exception) {
      show(_importMessage(exception.error, limits));
    } catch (error) {
      debugPrint('Import audio impossible : $error');
      show('settings.import_error'.tr());
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    NotifierProvider<StoredAudioNotifier, StoredAudio> provider,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(provider.notifier).remove();
    messenger.showSnackBar(SnackBar(content: Text('settings.removed'.tr())));
  }

  /// Enregistre la phrase au micro (la feuille d'enregistrement des
  /// pictogrammes).
  Future<void> _recordPhrase(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (_) => VoiceRecorderSheet(
        image: '',
        label: 'settings.phrase_sheet_label'.tr(),
        currentAudio: ref.read(phraseVoiceProvider).data,
        onSave: (audio, mimeType) async {
          if (audio.length > AudioLimits.phrase.maxBytes) {
            throw ArgumentError('settings.phrase_too_large'.tr());
          }
          await ref
              .read(phraseVoiceProvider.notifier)
              .save('data:$mimeType;base64,${base64Encode(audio)}');
        },
        onRemove: () => ref.read(phraseVoiceProvider.notifier).remove(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final customSound = ref.watch(customSoundProvider);
    final phrase = ref.watch(phraseVoiceProvider);
    final feedback = ref.read(feedbackServiceProvider);
    final language = context.locale.languageCode;
    final soundOn = settings.sonActive;
    final ownSound = settings.sonReussite == SonReussite.perso;
    final ownPhrase = settings.phraseReussite == PhraseReussite.enregistree;

    return _Section(
      icon: Icons.celebration_outlined,
      title: 'settings.section_feedback'.tr(),
      children: [
        Text(
          'settings.feedback_hint'.tr(),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (!soundOn) ...[
          const SizedBox(height: 12),
          _Notice(
            icon: Icons.volume_off_outlined,
            text: 'settings.sound_off_hint'.tr(),
          ),
        ],

        // --- Son de réussite ---
        _Label('settings.success_sound'.tr()),
        _Choices<SonReussite>(
          selected: settings.sonReussite,
          enabled: soundOn,
          onSelected: notifier.setSonReussite,
          choices: [
            (
              SonReussite.clochette,
              Icons.notifications_none_rounded,
              'settings.sound_bell'.tr(),
            ),
            (
              SonReussite.applaudissements,
              Icons.celebration_outlined,
              'settings.sound_applause'.tr(),
            ),
            (
              SonReussite.perso,
              Icons.upload_file_rounded,
              'settings.sound_custom'.tr(),
            ),
            (
              SonReussite.aucun,
              Icons.volume_off_outlined,
              'settings.sound_none'.tr(),
            ),
          ],
        ),
        if (ownSound) ...[
          const SizedBox(height: 10),
          _AudioTile(
            icon: customSound.isEmpty
                ? Icons.music_off_outlined
                : Icons.audio_file_outlined,
            title: customSound.isEmpty
                ? 'settings.custom_sound_none'.tr()
                : customSound.name,
            subtitle: 'settings.audio_formats'.tr(
              args: ['${AudioLimits.sound.maxDuration.inSeconds}'],
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: () => _import(
                  context,
                  ref,
                  customSoundProvider,
                  AudioLimits.sound,
                ),
                icon: const Icon(Icons.upload_file_rounded, size: 20),
                label: Text(
                  customSound.isEmpty
                      ? 'settings.import_file'.tr()
                      : 'settings.replace_file'.tr(),
                ),
              ),
              if (!customSound.isEmpty)
                _RemoveButton(
                  onPressed: () => _remove(context, ref, customSoundProvider),
                ),
            ],
          ),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: soundOn && settings.sonReussite != SonReussite.aucun
                ? feedback.playSuccessSound
                : null,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('settings.listen'.tr()),
          ),
        ),

        // --- Phrase d'encouragement ---
        _Label('settings.encouragement'.tr()),
        _Choices<PhraseReussite>(
          selected: settings.phraseReussite,
          enabled: soundOn,
          onSelected: notifier.setPhraseReussite,
          choices: [
            (
              PhraseReussite.bravo,
              Icons.thumb_up_alt_outlined,
              'settings.phrase_bravo'.tr(),
            ),
            (
              PhraseReussite.superbe,
              Icons.star_outline_rounded,
              'settings.phrase_super'.tr(),
            ),
            (
              PhraseReussite.enregistree,
              Icons.record_voice_over_outlined,
              'settings.phrase_recorded'.tr(),
            ),
          ],
        ),
        if (ownPhrase) ...[
          const SizedBox(height: 10),
          _AudioTile(
            icon: phrase.isEmpty
                ? Icons.mic_off_outlined
                : phrase.name.isEmpty
                ? Icons.mic_rounded
                : Icons.audio_file_outlined,
            title: phrase.isEmpty
                ? 'settings.phrase_missing'.tr()
                : phrase.name.isEmpty
                ? 'settings.phrase_recorded_name'.tr()
                : phrase.name,
            subtitle: 'settings.phrase_two_ways'.tr(
              args: ['${AudioLimits.phrase.maxDuration.inSeconds}'],
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: () => _recordPhrase(context, ref),
                icon: const Icon(Icons.mic_rounded, size: 20),
                label: Text(
                  phrase.isEmpty || phrase.name.isNotEmpty
                      ? 'settings.phrase_record'.tr()
                      : 'settings.phrase_rerecord'.tr(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _import(
                  context,
                  ref,
                  phraseVoiceProvider,
                  AudioLimits.phrase,
                ),
                icon: const Icon(Icons.upload_file_rounded, size: 20),
                label: Text('settings.import_file'.tr()),
              ),
              if (!phrase.isEmpty)
                _RemoveButton(
                  onPressed: () => _remove(context, ref, phraseVoiceProvider),
                ),
            ],
          ),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: soundOn
                ? () => feedback.sayEncouragement(language)
                : null,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text('settings.listen'.tr()),
          ),
        ),

        // --- Vibration ---
        _SwitchRow(
          title: 'settings.vibration'.tr(),
          subtitle: 'settings.vibration_hint'.tr(),
          value: settings.vibration,
          onChanged: notifier.setVibration,
        ),
        const SizedBox(height: 8),

        // --- Tout essayer ---
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed: soundOn || settings.vibration
                ? () => feedback.celebrate(language)
                : null,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text('settings.try_all'.tr()),
          ),
        ),
      ],
    );
  }
}

/// Des choix en pastilles, qui passent à la ligne quand le texte est grand
/// (aucun débordement à 150 %, ni en arabe).
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.choices,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final List<(T, IconData, String)> choices;
  final T selected;
  final bool enabled;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, icon, label) in choices)
          ChoiceChip(
            selected: value == selected,
            onSelected: enabled ? (_) => onSelected(value) : null,
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: value == selected
                      ? Colors.white
                      : enabled
                      ? ParentColors.text
                      : ParentColors.textSubtle,
                ),
                const SizedBox(width: 6),
                Flexible(child: Text(label)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Le son du parent (importé ou enregistré) : une icône, son nom, une
/// aide, puis les boutons (importer, enregistrer, supprimer).
class _AudioTile extends StatelessWidget {
  const _AudioTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ParentColors.pictoBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ParentColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(icon: icon, background: ParentColors.surface),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(14.5, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: ParentTheme.body(
                        12.5,
                        color: ParentColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: ParentColors.error),
      icon: const Icon(Icons.delete_outline, size: 20),
      label: Text('settings.remove_file'.tr()),
    );
  }
}

/// Un petit encadré d'information (son coupé…).
class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ParentColors.amberSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: ParentColors.amber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: ParentTheme.body(13.5, color: ParentColors.amber),
            ),
          ),
        ],
      ),
    );
  }
}

/// Petit titre d'un réglage dans une carte.
/// Appareil partagé : ce qu'il faut pour ouvrir l'espace d'un enfant
/// (libre, code parent, code image), et le code image de chaque enfant.
class _ChildSwitchSection extends ConsumerWidget {
  const _ChildSwitchSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.changementEnfant));
    final notifier = ref.read(settingsProvider.notifier);
    final muted = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: ParentColors.textSubtle);
    final hint = switch (mode) {
      ChangementEnfant.libre => 'settings.child_switch_free_hint',
      ChangementEnfant.codeParent => 'settings.child_switch_parent_hint',
      ChangementEnfant.codeImage => 'settings.child_switch_picture_hint',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        _Label('settings.child_switch'.tr()),
        const SizedBox(height: 8),
        _Choices<ChangementEnfant>(
          choices: [
            (
              ChangementEnfant.codeParent,
              Icons.lock_outline_rounded,
              'settings.child_switch_parent'.tr(),
            ),
            (
              ChangementEnfant.codeImage,
              Icons.grid_view_rounded,
              'settings.child_switch_picture'.tr(),
            ),
            (
              ChangementEnfant.libre,
              Icons.lock_open_rounded,
              'settings.child_switch_free'.tr(),
            ),
          ],
          selected: mode,
          enabled: true,
          onSelected: notifier.setChangementEnfant,
        ),
        const SizedBox(height: 6),
        Text(hint.tr(), style: muted),
        if (mode == ChangementEnfant.codeImage) const _PictureCodeList(),
      ],
    );
  }
}

/// Chaque enfant et son code image : le choisir, le changer, le retirer.
class _PictureCodeList extends ConsumerWidget {
  const _PictureCodeList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider).value ?? const <Child>[];
    final codes = ref.watch(pictureCodesProvider);
    return Column(
      children: [
        for (final child in children)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: ChildAvatar(
              firstName: child.firstName,
              photo: child.photo,
              avatar: child.avatar,
              radius: 20,
            ),
            title: Text(child.firstName),
            subtitle: Text(
              codes.contains(child.id)
                  ? 'settings.picture_code_ok'.tr()
                  : 'settings.picture_code_none'.tr(),
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                if (codes.contains(child.id))
                  IconButton(
                    tooltip: 'settings.picture_code_remove'.tr(),
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => ref
                        .read(pictureCodesProvider.notifier)
                        .remove(child.id),
                  ),
                TextButton(
                  onPressed: () => showCreatePictureCode(context, child),
                  child: Text(
                    codes.contains(child.id)
                        ? 'settings.picture_code_change'.tr()
                        : 'settings.picture_code_set'.tr(),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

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
