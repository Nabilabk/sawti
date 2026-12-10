import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../data/sentence_words.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../help/help_button.dart';
import '../help/help_topics.dart';
import 'arasaac_search_tab.dart';
import 'category_widgets.dart';
import 'voice_add_tab.dart';

/// Ajout d'un pictogramme pour l'enfant actif : une photo (appareil ou
/// galerie), une recherche dans la banque ARASAAC, ou des mots dits au
/// micro.
class AddPictogramScreen extends ConsumerStatefulWidget {
  const AddPictogramScreen({super.key, this.category});

  /// Catégorie proposée. Donnée quand un autre écran attend **un**
  /// pictogramme (étape de routine, récompense) : il lui est renvoyé.
  final String? category;

  /// Taille maximale de la photo, en pixels. Petite, car la photo est
  /// rangée dans le document Firestore (1 Mo au plus).
  static const double maxPhotoSize = 400;

  @override
  ConsumerState<AddPictogramScreen> createState() => _AddPictogramScreenState();
}

class _AddPictogramScreenState extends ConsumerState<AddPictogramScreen> {
  final _formKey = GlobalKey<FormState>();
  final _labelFr = TextEditingController();
  final _labelAr = TextEditingController();
  late String _category = widget.category ?? addableCategories.first;

  /// Voix du parent (`data:audio/...`), ou vide : voix de l'app.
  String _audio = '';
  Uint8List? _photo;
  String _photoType = 'image/jpeg';
  bool _loading = false;

  @override
  void dispose() {
    _labelFr.dispose();
    _labelAr.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// La photo est réduite et compressée dès qu'elle est choisie.
  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: AddPictogramScreen.maxPhotoSize,
        maxHeight: AddPictogramScreen.maxPhotoSize,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > PictogramRepository.maxPhotoBytes) {
        _showMessage('parent.photoTooLarge'.tr());
        return;
      }
      setState(() {
        _photo = bytes;
        _photoType = file.mimeType ?? 'image/jpeg';
      });
    } catch (_) {
      if (mounted) _showMessage('parent.photoError'.tr());
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final photo = _photo;
    if (photo == null) {
      _showMessage('parent.photoRequired'.tr());
      return;
    }
    final repository = ref.read(pictogramRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;

    setState(() => _loading = true);
    try {
      final pictogram = await repository.addPictogram(
        childId: child.id,
        labelFr: _labelFr.text.trim(),
        labelAr: _labelAr.text.trim(),
        category: _category,
        photo: photo,
        mimeType: _photoType,
        audioUrl: _audio,
      );
      if (mounted) context.pop(pictogram);
    } catch (_) {
      if (mounted) {
        _showMessage('parent.addPictogramError'.tr());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Onglet « Photo » : le formulaire d'origine.
  Widget _photoTab() {
    final photo = _photo;
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: photo == null
                          ? Icon(
                              Icons.add_a_photo_outlined,
                              size: 64,
                              color: colorScheme.primary,
                            )
                          : Image.memory(photo, fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text('parent.photo'.tr()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text('parent.gallery'.tr()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _labelFr,
                    decoration: InputDecoration(
                      labelText: 'parent.wordFrench'.tr(),
                    ),
                    textInputAction: TextInputAction.next,
                    validator: (value) => (value?.trim() ?? '').isEmpty
                        ? 'parent.wordFrenchRequired'.tr()
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _labelAr,
                    decoration: InputDecoration(
                      labelText: 'parent.wordArabic'.tr(),
                    ),
                    textDirection: ui.TextDirection.rtl,
                    textInputAction: TextInputAction.next,
                    validator: (value) => (value?.trim() ?? '').isEmpty
                        ? 'parent.wordArabicRequired'.tr()
                        : null,
                  ),
                  const SizedBox(height: 16),
                  CategoryField(
                    value: _category,
                    onChanged: (value) => setState(() => _category = value),
                  ),
                  const SizedBox(height: 16),
                  VoiceField(
                    audioUrl: _audio,
                    image: '',
                    label: () => context.locale.languageCode == 'ar'
                        ? _labelAr.text
                        : _labelFr.text,
                    onChanged: (audio) => setState(() => _audio = audio),
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : Text('parent.save'.tr()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('parent.addPictogramTitle'.tr()),
          actions: const [
            HelpButton(topic: HelpTopic.pictogram, related: [HelpTopic.voice]),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: 'parent.tabPhoto'.tr()),
              Tab(text: 'parent.tabSearch'.tr()),
              Tab(text: 'parent.tabVoice'.tr()),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _photoTab(),
            ArasaacSearchTab(category: widget.category),
            VoiceAddTab(category: widget.category),
          ],
        ),
      ),
    );
  }
}
