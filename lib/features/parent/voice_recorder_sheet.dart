import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';

/// Ouvre la fiche d'un pictogramme : grande image, mot, et la voix du
/// parent (enregistrer, réécouter, valider ou recommencer).
Future<void> showPictogramSheet(BuildContext context, Pictogram pictogram) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: ParentColors.surface,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final arabic = context.locale.languageCode == 'ar';
        return VoiceRecorderSheet(
          image: pictogram.image,
          label: arabic ? pictogram.labelAr : pictogram.labelFr,
          currentAudio: pictogram.audioUrl,
          onSave: (audio, mimeType) async {
            final repository = ref.read(pictogramRepositoryProvider);
            final child = ref.read(selectedChildProvider);
            if (repository == null || child == null) return;
            await repository.setVoice(
              childId: child.id,
              pictogramId: pictogram.id,
              audio: audio,
              mimeType: mimeType,
            );
          },
          onRemove: () async {
            final repository = ref.read(pictogramRepositoryProvider);
            final child = ref.read(selectedChildProvider);
            if (repository == null || child == null) return;
            await repository.removeVoice(child.id, pictogram.id);
          },
        );
      },
    ),
  );
}

enum _Step { idle, recording, recorded, saving }

/// Enregistrement de la voix du parent (darija, voix de maman…) : elle
/// remplace la synthèse vocale. Sert aux pictogrammes (tableau, jeux,
/// barre de phrase) et aux pages des histoires.
class VoiceRecorderSheet extends ConsumerStatefulWidget {
  const VoiceRecorderSheet({
    super.key,
    required this.image,
    required this.label,
    required this.currentAudio,
    required this.onSave,
    required this.onRemove,
    this.maxDuration = defaultMaxDuration,
  });

  /// Image et texte montrés en haut de la feuille.
  final String image;
  final String label;

  /// Voix déjà enregistrée (`data:audio/...`), ou vide.
  final String currentAudio;

  /// Enregistre la nouvelle voix (octets et type, `audio/mp4` ou
  /// `audio/wav`). Une erreur levée ici est montrée au parent.
  final Future<void> Function(Uint8List audio, String mimeType) onSave;

  /// Retire la voix enregistrée.
  final Future<void> Function() onRemove;

  /// Durée maximale d'un enregistrement.
  final Duration maxDuration;

  /// Pour un mot : 5 s suffisent.
  static const Duration defaultMaxDuration = Duration(seconds: 5);

  @override
  ConsumerState<VoiceRecorderSheet> createState() => _VoiceRecorderSheetState();
}

class _VoiceRecorderSheetState extends ConsumerState<VoiceRecorderSheet> {
  final AudioRecorder _recorder = AudioRecorder();
  _Step _step = _Step.idle;

  /// Fichier (ou adresse `blob:` sur le web) du dernier enregistrement.
  String? _path;
  Duration _elapsed = Duration.zero;
  Timer? _ticker;
  String? _error;

  /// Le web n'enregistre pas en AAC : WAV à la place (5 s ≈ 160 Ko).
  static bool get _useWav => kIsWeb;

  @override
  void dispose() {
    _ticker?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    final allowed = await _recorder.hasPermission();
    // La feuille a pu être fermée pendant chaque attente : on s'arrête.
    if (!mounted) return;
    if (!allowed) {
      setState(() => _error = 'voice.permission'.tr());
      return;
    }
    await ref.read(voicePlayerProvider).stop();
    final path = kIsWeb
        ? ''
        : '${(await getTemporaryDirectory()).path}/'
              'sawti_record_${DateTime.now().millisecondsSinceEpoch}.m4a';
    if (!mounted) return;
    try {
      await _recorder.start(
        RecordConfig(
          encoder: _useWav ? AudioEncoder.wav : AudioEncoder.aacLc,
          bitRate: 32000,
          sampleRate: _useWav ? 16000 : 22050,
          numChannels: 1,
        ),
        path: path,
      );
    } catch (error) {
      debugPrint('Enregistrement impossible : $error');
      if (mounted) setState(() => _error = 'voice.record_error'.tr());
      return;
    }
    if (!mounted) return;
    setState(() {
      _step = _Step.recording;
      _elapsed = Duration.zero;
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _elapsed += const Duration(milliseconds: 100));
      if (_elapsed >= widget.maxDuration) _stop();
    });
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    _ticker = null;
    final path = await _recorder.stop();
    if (!mounted) return;
    setState(() {
      _path = path;
      _step = path == null ? _Step.idle : _Step.recorded;
      if (path == null) _error = 'voice.record_error'.tr();
    });
    if (path != null) _listen();
  }

  void _listen() {
    final path = _path;
    if (path != null) ref.read(voicePlayerProvider).playFile(path);
  }

  Future<Uint8List> _readRecording(String path) async {
    if (kIsWeb) return (await http.get(Uri.parse(path))).bodyBytes;
    return File(path).readAsBytes();
  }

  Future<void> _save() async {
    final path = _path;
    if (path == null) return;
    setState(() => _step = _Step.saving);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onSave(
        await _readRecording(path),
        _useWav ? 'audio/wav' : 'audio/mp4',
      );
      if (!kIsWeb) unawaited(File(path).delete().catchError((_) => File(path)));
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text('voice.saved'.tr())));
    } catch (error) {
      debugPrint('Voix non enregistrée : $error');
      if (!mounted) return;
      setState(() {
        _step = _Step.recorded;
        _error = 'voice.save_error'.tr();
      });
    }
  }

  Future<void> _remove() async {
    await widget.onRemove();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasVoice = widget.currentAudio.isNotEmpty;
    final error = _error;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 160,
                height: 160,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ParentColors.pictoBackground,
                  borderRadius: BorderRadius.circular(20),
                ),
                // Pas encore d'image (page en cours de création) : un
                // micro plutôt qu'une image cassée.
                child: widget.image.isEmpty
                    ? const Icon(
                        Icons.record_voice_over_rounded,
                        size: 72,
                        color: ParentColors.textMuted,
                      )
                    : PictogramImage(widget.image),
              ),
            ),
            const SizedBox(height: 12),
            if (widget.label.isNotEmpty)
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: ParentTheme.display(24),
              ),
            const SizedBox(height: 4),
            Text(
              hasVoice ? 'voice.has_voice'.tr() : 'voice.no_voice'.tr(),
              textAlign: TextAlign.center,
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            ),
            const SizedBox(height: 20),
            ..._actions(),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error,
                textAlign: TextAlign.center,
                style: ParentTheme.body(14, color: ParentColors.error),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _actions() {
    switch (_step) {
      case _Step.idle:
        return [
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.mic_rounded),
            label: Text('voice.record'.tr()),
          ),
          if (widget.currentAudio.isNotEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () =>
                  ref.read(voicePlayerProvider).play(widget.currentAudio),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text('voice.play_current'.tr()),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: ParentColors.error),
              onPressed: _remove,
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text('voice.remove'.tr()),
            ),
          ],
        ];
      case _Step.recording:
        final seconds = widget.maxDuration.inSeconds - _elapsed.inSeconds;
        return [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 10,
              value:
                  _elapsed.inMilliseconds / widget.maxDuration.inMilliseconds,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'voice.recording'.tr(namedArgs: {'seconds': '$seconds'}),
            textAlign: TextAlign.center,
            style: ParentTheme.body(15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: _stop,
            icon: const Icon(Icons.stop_rounded),
            label: Text('voice.stop'.tr()),
          ),
        ];
      case _Step.recorded:
      case _Step.saving:
        final saving = _step == _Step.saving;
        return [
          OutlinedButton.icon(
            onPressed: saving ? null : _listen,
            icon: const Icon(Icons.replay_rounded),
            label: Text('voice.listen'.tr()),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: saving ? null : _start,
                  icon: const Icon(Icons.mic_rounded),
                  label: Text('voice.retry'.tr()),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: saving ? null : _save,
                  icon: saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text('voice.validate'.tr()),
                ),
              ),
            ],
          ),
        ];
    }
  }
}
