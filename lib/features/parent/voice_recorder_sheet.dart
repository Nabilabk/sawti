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
    builder: (context) => VoiceRecorderSheet(pictogram: pictogram),
  );
}

enum _Step { idle, recording, recorded, saving }

/// Enregistrement de la voix du parent pour un pictogramme (5 s au plus).
/// Permet la darija ou la voix de maman : elle remplace la synthèse
/// vocale dans le tableau, les jeux et la barre de phrase.
class VoiceRecorderSheet extends ConsumerStatefulWidget {
  const VoiceRecorderSheet({super.key, required this.pictogram});

  final Pictogram pictogram;

  /// Durée maximale d'un enregistrement.
  static const Duration maxDuration = Duration(seconds: 5);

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

  String get _label => context.locale.languageCode == 'ar'
      ? widget.pictogram.labelAr
      : widget.pictogram.labelFr;

  Future<void> _start() async {
    setState(() => _error = null);
    if (!await _recorder.hasPermission()) {
      setState(() => _error = 'voice.permission'.tr());
      return;
    }
    await ref.read(voicePlayerProvider).stop();
    final path = kIsWeb
        ? ''
        : '${(await getTemporaryDirectory()).path}/'
              'sawti_record_${DateTime.now().millisecondsSinceEpoch}.m4a';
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
      setState(() => _error = 'voice.record_error'.tr());
      return;
    }
    setState(() {
      _step = _Step.recording;
      _elapsed = Duration.zero;
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      setState(() => _elapsed += const Duration(milliseconds: 100));
      if (_elapsed >= VoiceRecorderSheet.maxDuration) _stop();
    });
  }

  Future<void> _stop() async {
    _ticker?.cancel();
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
    final repository = ref.read(pictogramRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (path == null || repository == null || child == null) return;
    setState(() => _step = _Step.saving);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repository.setVoice(
        childId: child.id,
        pictogramId: widget.pictogram.id,
        audio: await _readRecording(path),
        mimeType: _useWav ? 'audio/wav' : 'audio/mp4',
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
    final repository = ref.read(pictogramRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    await repository.removeVoice(child.id, widget.pictogram.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pictogram = widget.pictogram;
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
                child: PictogramImage(pictogram.image),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _label,
              textAlign: TextAlign.center,
              style: ParentTheme.display(24),
            ),
            const SizedBox(height: 4),
            Text(
              pictogram.hasVoice
                  ? 'voice.has_voice'.tr()
                  : 'voice.no_voice'.tr(),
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
          if (widget.pictogram.hasVoice) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () =>
                  ref.read(voicePlayerProvider).play(widget.pictogram.audioUrl),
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
        final seconds =
            VoiceRecorderSheet.maxDuration.inSeconds - _elapsed.inSeconds;
        return [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 10,
              value:
                  _elapsed.inMilliseconds /
                  VoiceRecorderSheet.maxDuration.inMilliseconds,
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
