import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../data/repositories/avatar_photos_repository.dart';
import '../../app/theme.dart';
import '../../data/child_profile.dart';
import '../profile/photo_crop_dialog.dart';
import '../profile/avatar_creator_screen.dart';
import '../profile/web_camera_dialog.dart';

/// Ce que le parent a saisi dans le formulaire. [photo] est
/// `data:image/jpeg;base64,...` ou vide.
typedef ChildFormResult = ({
  String firstName,
  int age,
  String language,
  String photo,
  String avatar,
  String favoriteColor,
});

/// Taille maximale de la photo de profil (elle est rangée dans le
/// document de l'enfant, qui est relu souvent : on la garde petite).
const int maxChildPhotoBytes = 200 * 1024;

/// Formulaire d'un enfant : photo, prénom, âge et langue. Avec [child], les
/// champs sont pré-remplis pour le modifier. Renvoie `null` si annulé.
Future<ChildFormResult?> showChildFormDialog(
  BuildContext context, {
  Child? child,
}) {
  return showDialog<ChildFormResult>(
    context: context,
    builder: (context) => _ChildFormDialog(child: child),
  );
}

class _ChildFormDialog extends ConsumerStatefulWidget {
  const _ChildFormDialog({this.child});

  final Child? child;

  @override
  ConsumerState<_ChildFormDialog> createState() => _ChildFormDialogState();
}

class _ChildFormDialogState extends ConsumerState<_ChildFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.child?.firstName);
  late final _age = TextEditingController(
    text: widget.child == null ? '' : '${widget.child!.age}',
  );
  late String _language = widget.child?.language ?? 'fr';
  late String _photo = widget.child?.photo ?? '';
  late String _avatar = widget.child?.avatar ?? '';
  late String _color = widget.child?.favoriteColor ?? '';
  String? _photoError;

  @override
  void dispose() {
    _firstName.dispose();
    _age.dispose();
    super.dispose();
  }

  /// Photo de l'appareil photo ou de la galerie, puis recadrage en cercle
  /// (400 × 400 px, JPEG). Choisir une photo retire l'avatar animal.
  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final Uint8List? bytes;
      if (kIsWeb && source == ImageSource.camera) {
        // Sur ordinateur, image_picker ouvre l'explorateur de fichiers :
        // on utilise la webcam.
        bytes = await showWebCameraDialog(context);
      } else {
        // Assez grande pour pouvoir zoomer pendant le recadrage.
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 90,
        );
        bytes = file == null ? null : await file.readAsBytes();
      }
      if (bytes == null || !mounted) return;
      final cropped = await showPhotoCropDialog(context, bytes);
      if (cropped == null || !mounted) return;
      // Taille réelle des données (le base64 est 4/3 plus long).
      final size = (cropped.length - cropped.indexOf(',') - 1) * 3 ~/ 4;
      if (size > maxChildPhotoBytes) {
        setState(() => _photoError = 'parent.photoTooLarge'.tr());
        return;
      }
      setState(() {
        _photo = cropped;
        _avatar = '';
        _photoError = null;
      });
    } catch (_) {
      if (mounted) setState(() => _photoError = 'parent.photoError'.tr());
    }
  }

  /// Ouvre le créateur d'avatar. L'avatar composé devient la photo (et
  /// entrera dans l'historique à l'enregistrement).
  Future<void> _createAvatar() async {
    final created = await showAvatarCreator(context);
    if (created == null || !mounted) return;
    setState(() {
      _photo = created;
      _avatar = '';
      _photoError = null;
    });
  }

  /// Roue de couleurs pour choisir n'importe quelle couleur, avec un aperçu
  /// en direct (jour et soir). La couleur est adoucie et rendue lisible
  /// avant d'être enregistrée.
  Future<void> _pickCustomColor() async {
    var raw = colorFromProfile(_color) ?? AppTheme.primary;
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final prepared = prepareChildColor(raw);
          Widget preview(bool dark) {
            final theme = AppTheme.withAccent(
              dark ? AppTheme.dark : AppTheme.light,
              prepared.color,
            );
            return Expanded(
              child: Theme(
                data: theme,
                child: Builder(
                  builder: (context) {
                    final scheme = Theme.of(context).colorScheme;
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: scheme.primary, width: 3),
                      ),
                      child: Column(
                        children: [
                          Text(
                            dark
                                ? 'profile.color_preview_dark'.tr()
                                : 'profile.color_preview_light'.tr(),
                            style: theme.textTheme.labelMedium,
                          ),
                          const SizedBox(height: 6),
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: scheme.primaryContainer,
                            child: Icon(
                              Icons.face,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'common.communicate'.tr(),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
          }

          return AlertDialog(
            title: Text('profile.color_pick_title'.tr()),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ColorPicker(
                    color: raw,
                    onColorChanged: (color) =>
                        setDialogState(() => raw = color),
                    pickersEnabled: const {
                      ColorPickerType.wheel: true,
                      ColorPickerType.primary: false,
                      ColorPickerType.accent: false,
                      ColorPickerType.both: false,
                      ColorPickerType.bw: false,
                      ColorPickerType.custom: false,
                    },
                    enableShadesSelection: false,
                    wheelDiameter: 220,
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 12),
                  // Aperçu en direct : l'accueil de l'enfant, le jour et le
                  // soir.
                  Row(
                    children: [
                      preview(false),
                      const SizedBox(width: 12),
                      preview(true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    prepared.adjusted
                        ? 'profile.color_adjusted'.tr()
                        : 'profile.color_soft_note'.tr(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: prepared.adjusted
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('common.cancel'.tr()),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop(colorToProfile(prepared.color)),
                child: Text('profile.color_ok'.tr()),
              ),
            ],
          );
        },
      ),
    );
    if (picked != null && mounted) setState(() => _color = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    // Historique des photos : l'ancienne photo (si elle est remplacée) et
    // la nouvelle, pour pouvoir les remettre plus tard sans les reprendre.
    final child = widget.child;
    final history = ref.read(avatarPhotosRepositoryProvider);
    if (child != null && history != null) {
      final now = DateTime.now();
      if (child.photo.isNotEmpty && child.photo != _photo) {
        unawaited(
          history.save(
            child.id,
            child.photo,
            date: now.subtract(const Duration(seconds: 1)),
          ),
        );
      }
      if (_photo.isNotEmpty) {
        unawaited(history.save(child.id, _photo, date: now));
      }
    }

    Navigator.of(context).pop<ChildFormResult>((
      firstName: _firstName.text.trim(),
      age: int.parse(_age.text.trim()),
      language: _language,
      photo: _photo,
      avatar: _avatar,
      favoriteColor: _color,
    ));
  }

  /// Retirer une photo de l'historique (après confirmation).
  Future<void> _deleteFromHistory(AvatarPhoto photo) async {
    final child = widget.child;
    final history = ref.read(avatarPhotosRepositoryProvider);
    if (child == null || history == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text('profile.delete_photo_question'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('profile.delete_photo'.tr()),
          ),
        ],
      ),
    );
    if (confirmed == true) await history.delete(child.id, photo.id);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final childId = widget.child?.id;
    final history = childId == null
        ? const <AvatarPhoto>[]
        : ref.watch(avatarPhotosProvider(childId)).value ?? const [];
    return AlertDialog(
      title: Text(
        widget.child == null
            ? 'parent.addChildTitle'.tr()
            : 'parent.editChildTitle'.tr(),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ValueListenableBuilder(
                  valueListenable: _firstName,
                  builder: (context, value, _) => ChildAvatar(
                    firstName: value.text,
                    photo: _photo,
                    avatar: _avatar,
                    radius: 40,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_photo.isNotEmpty)
                Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() => _photo = ''),
                    icon: const Icon(Icons.hide_image_outlined),
                    label: Text('parent.removePhoto'.tr()),
                  ),
                ),
              if (_photoError != null)
                Text(
                  _photoError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _firstName,
                decoration: InputDecoration(labelText: 'parent.firstName'.tr()),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (value) => (value?.trim() ?? '').isEmpty
                    ? 'parent.firstNameRequired'.tr()
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _age,
                decoration: InputDecoration(labelText: 'parent.age'.tr()),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final age = int.tryParse(value?.trim() ?? '');
                  if (age == null || age < 1 || age > 18) {
                    return 'parent.ageRangeError'.tr();
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              Text('parent.language'.tr(), style: textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'fr', label: Text('common.french'.tr())),
                  ButtonSegment(value: 'ar', label: Text('common.arabic'.tr())),
                ],
                selected: {_language},
                onSelectionChanged: (selection) =>
                    setState(() => _language = selection.first),
              ),
              const SizedBox(height: 24),
              Text('profile.avatar'.tr(), style: textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in avatarIds)
                    _ChoiceCircle(
                      label: 'profile.animal_$id'.tr(),
                      selected: _avatar == id,
                      // Un deuxième appui retire l'avatar.
                      onTap: () =>
                          setState(() => _avatar = _avatar == id ? '' : id),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Image.asset(avatarAsset(id)),
                      ),
                    ),
                  // La photo de l'enfant (ou de son doudou, d'un dessin…).
                  if (ChildAvatar.imageOf(_photo) case final photo?)
                    _ChoiceCircle(
                      label: 'profile.my_photo'.tr(),
                      selected: _avatar.isEmpty,
                      onTap: () => setState(() => _avatar = ''),
                      child: ClipOval(
                        child: Image(image: photo, fit: BoxFit.cover),
                      ),
                    ),
                  // Les anciennes photos : toucher pour la remettre,
                  // la petite croix pour la retirer de l'historique.
                  for (final old in history)
                    if (old.photo != _photo)
                      if (ChildAvatar.imageOf(old.photo) case final image?)
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _ChoiceCircle(
                              label: 'profile.old_photo'.tr(),
                              selected: false,
                              onTap: () => setState(() {
                                _photo = old.photo;
                                _avatar = '';
                              }),
                              child: ClipOval(
                                child: Image(image: image, fit: BoxFit.cover),
                              ),
                            ),
                            PositionedDirectional(
                              top: -6,
                              end: -6,
                              child: Material(
                                color: Theme.of(context).colorScheme.surface,
                                shape: const CircleBorder(),
                                elevation: 1,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => _deleteFromHistory(old),
                                  child: const Padding(
                                    padding: EdgeInsets.all(2),
                                    child: Icon(Icons.close, size: 16),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                  _ChoiceCircle(
                    label: 'parent.camera'.tr(),
                    selected: false,
                    onTap: () => _pickPhoto(ImageSource.camera),
                    child: const Icon(Icons.photo_camera_outlined, size: 28),
                  ),
                  _ChoiceCircle(
                    label: 'parent.gallery'.tr(),
                    selected: false,
                    onTap: () => _pickPhoto(ImageSource.gallery),
                    child: const Icon(Icons.photo_library_outlined, size: 28),
                  ),
                  _ChoiceCircle(
                    label: 'profile.creator_open'.tr(),
                    selected: false,
                    onTap: _createAvatar,
                    child: const Icon(Icons.palette_outlined, size: 28),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text('profile.color'.tr(), style: textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in favoriteColors.entries)
                    _ChoiceCircle(
                      label: 'profile.color_${entry.key}'.tr(),
                      selected: _color == entry.key,
                      color: entry.value,
                      onTap: () => setState(
                        () => _color = _color == entry.key ? '' : entry.key,
                      ),
                      child: _color == entry.key
                          ? const Icon(Icons.check, color: AppTheme.text)
                          : null,
                    ),
                  // La couleur libre déjà choisie (si ce n'est pas une des 5).
                  if (!favoriteColors.containsKey(_color))
                    if (colorFromProfile(_color) case final custom?)
                      _ChoiceCircle(
                        label: 'profile.color_custom'.tr(),
                        selected: true,
                        color: custom,
                        onTap: _pickCustomColor,
                        child: const Icon(Icons.check, color: AppTheme.text),
                      ),
                  // N'importe quelle couleur, avec la roue.
                  _ChoiceCircle(
                    label: 'profile.color_custom'.tr(),
                    selected: false,
                    onTap: _pickCustomColor,
                    child: const Icon(Icons.colorize, size: 26),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.child == null ? 'parent.add'.tr() : 'parent.save'.tr(),
          ),
        ),
      ],
    );
  }
}

/// Un rond à choisir (avatar ou couleur), entouré quand il est choisi.
class _ChoiceCircle extends StatelessWidget {
  const _ChoiceCircle({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = Colors.white,
    this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Colors.black12,
                width: selected ? 4 : 1,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
