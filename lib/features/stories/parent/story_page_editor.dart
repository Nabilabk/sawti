import 'package:easy_localization/easy_localization.dart' hide TextDirection;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../app/parent_theme.dart';
import '../../../data/models/story.dart';
import '../../../data/repositories/story_repository.dart';
import '../../parent/voice_recorder_sheet.dart';
import '../story_reader_screen.dart';
import 'story_image_picker.dart';

/// Ouvre l'écran d'une page (nouvelle si [page] est `null`). Renvoie la
/// page validée, ou `null` si le parent revient en arrière.
Future<StoryPage?> editStoryPage(BuildContext context, {StoryPage? page}) {
  return Navigator.of(context).push<StoryPage>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => StoryPageEditor(page: page),
    ),
  );
}

/// Une page : son image, sa phrase en français et en arabe, et l'aperçu
/// en direct de la page telle que l'enfant la verra.
class StoryPageEditor extends StatefulWidget {
  const StoryPageEditor({super.key, this.page});

  final StoryPage? page;

  @override
  State<StoryPageEditor> createState() => _StoryPageEditorState();
}

class _StoryPageEditorState extends State<StoryPageEditor> {
  final _formKey = GlobalKey<FormState>();
  late final _texteFr = TextEditingController(text: widget.page?.texteFr);
  late final _texteAr = TextEditingController(text: widget.page?.texteAr);
  late String _image = widget.page?.image ?? '';

  /// Voix du parent pour cette page (`data:audio/...`), ou vide.
  late String _audio = widget.page?.audioUrl ?? '';
  late String _previewLanguage = context.locale.languageCode;
  bool _missingImage = false;

  @override
  void initState() {
    super.initState();
    // L'aperçu suit la saisie.
    _texteFr.addListener(_refresh);
    _texteAr.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _texteFr.dispose();
    _texteAr.dispose();
    super.dispose();
  }

  StoryPage get _page => StoryPage(
    image: _image,
    texteFr: _texteFr.text.trim(),
    texteAr: _texteAr.text.trim(),
    audioUrl: _audio,
  );

  Future<void> _chooseImage() async {
    final image = await showStoryImagePicker(context);
    if (image == null || !mounted) return;
    setState(() {
      _image = image;
      _missingImage = false;
    });
  }

  /// Durée maximale de la voix d'une page : une phrase courte.
  static const Duration _maxVoice = Duration(seconds: 8);

  /// Enregistre la voix du parent pour la page (réutilise l'enregistreur
  /// des pictogrammes). Elle n'est envoyée qu'avec l'histoire.
  Future<void> _recordVoice() {
    final language = _previewLanguage;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (context) => VoiceRecorderSheet(
        image: _image,
        label: _page.text(language),
        currentAudio: _audio,
        maxDuration: _maxVoice,
        onSave: (audio, mimeType) async {
          if (audio.length > StoryRepository.maxVoiceBytes) {
            throw ArgumentError('Voix trop lourde : ${audio.length} octets.');
          }
          if (!mounted) return;
          setState(
            () => _audio = 'data:$mimeType;base64,${base64Encode(audio)}',
          );
        },
        onRemove: () async {
          if (mounted) setState(() => _audio = '');
        },
      ),
    );
  }

  void _validate() {
    final textsOk = _formKey.currentState!.validate();
    setState(() => _missingImage = _image.isEmpty);
    if (!textsOk || _image.isEmpty) return;
    Navigator.of(context).pop(_page);
  }

  String? _required(String? value) => (value?.trim() ?? '').isEmpty
      ? 'stories.editor.text_required'.tr()
      : null;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _chooseImage,
            icon: const Icon(Icons.image_outlined),
            label: Text(
              _image.isEmpty
                  ? 'stories.editor.choose_image'.tr()
                  : 'stories.editor.change_image'.tr(),
            ),
          ),
          if (_missingImage) ...[
            const SizedBox(height: 4),
            Text(
              'stories.editor.image_required'.tr(),
              style: textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _texteFr,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'stories.editor.text_fr'.tr(),
              helperText: 'stories.editor.text_hint'.tr(),
            ),
            validator: _required,
            onTap: () => setState(() => _previewLanguage = 'fr'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _texteAr,
            textDirection: TextDirection.rtl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'stories.editor.text_ar'.tr(),
            ),
            validator: _required,
            onTap: () => setState(() => _previewLanguage = 'ar'),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(_audio.isEmpty ? Icons.mic_none : Icons.mic),
              title: Text('stories.editor.voice'.tr()),
              subtitle: Text(
                _audio.isEmpty
                    ? 'stories.editor.voice_none'.tr()
                    : 'stories.editor.has_voice'.tr(),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _recordVoice,
            ),
          ),
        ],
      ),
    );

    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'stories.editor.preview'.tr(),
                style: textTheme.titleSmall,
              ),
            ),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'fr', label: Text('common.french'.tr())),
                ButtonSegment(value: 'ar', label: Text('common.arabic'.tr())),
              ],
              selected: {_previewLanguage},
              onSelectionChanged: (value) =>
                  setState(() => _previewLanguage = value.first),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 360,
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: _image.isEmpty
              ? Center(
                  child: Icon(
                    Icons.image_outlined,
                    size: 64,
                    color: Theme.of(context).disabledColor,
                  ),
                )
              : StoryPageView(page: _page, language: _previewLanguage),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.page == null
              ? 'stories.editor.new_page'.tr()
              : 'stories.editor.edit_page'.tr(),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Tablette : le formulaire à côté de l'aperçu.
            final wide = constraints.maxWidth >= 840;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: form),
                        const SizedBox(width: 24),
                        Expanded(child: preview),
                      ],
                    )
                  else ...[
                    form,
                    const SizedBox(height: 24),
                    preview,
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _validate,
                    child: Text('stories.editor.validate'.tr()),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
