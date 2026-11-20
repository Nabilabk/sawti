import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../app/theme.dart';
import '../../data/child_profile.dart';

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

class _ChildFormDialog extends StatefulWidget {
  const _ChildFormDialog({this.child});

  final Child? child;

  @override
  State<_ChildFormDialog> createState() => _ChildFormDialogState();
}

class _ChildFormDialogState extends State<_ChildFormDialog> {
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

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      // Photo réduite dès la prise : 400 px suffisent pour un avatar.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > maxChildPhotoBytes) {
        setState(() => _photoError = 'parent.photoTooLarge'.tr());
        return;
      }
      setState(() {
        _photo = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        _photoError = null;
      });
    } catch (_) {
      setState(() => _photoError = 'parent.photoError'.tr());
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop<ChildFormResult>((
      firstName: _firstName.text.trim(),
      age: int.parse(_age.text.trim()),
      language: _language,
      photo: _photo,
      avatar: _avatar,
      favoriteColor: _color,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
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
                    radius: 40,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text('parent.camera'.tr()),
                  ),
                  TextButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text('parent.gallery'.tr()),
                  ),
                  if (_photo.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => setState(() => _photo = ''),
                      icon: const Icon(Icons.hide_image_outlined),
                      label: Text('parent.removePhoto'.tr()),
                    ),
                ],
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
