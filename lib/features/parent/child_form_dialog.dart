import 'package:flutter/material.dart';

import '../../data/models/child.dart';

/// Ce que le parent a saisi dans le formulaire.
typedef ChildFormResult = ({String firstName, int age, String language});

/// Formulaire d'un enfant : prénom, âge et langue. Avec [child], les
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

  @override
  void dispose() {
    _firstName.dispose();
    _age.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop<ChildFormResult>((
      firstName: _firstName.text.trim(),
      age: int.parse(_age.text.trim()),
      language: _language,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.child == null ? 'Ajouter un enfant' : 'Modifier le profil',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _firstName,
                decoration: const InputDecoration(labelText: 'Prénom'),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (value) => (value?.trim() ?? '').isEmpty
                    ? 'Entrez le prénom.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _age,
                decoration: const InputDecoration(labelText: 'Âge'),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final age = int.tryParse(value?.trim() ?? '');
                  if (age == null || age < 1 || age > 18) {
                    return 'Entrez un âge entre 1 et 18 ans.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              Text('Langue', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'fr', label: Text('Français')),
                  ButtonSegment(value: 'ar', label: Text('العربية')),
                ],
                selected: {_language},
                onSelectionChanged: (selection) =>
                    setState(() => _language = selection.first),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.child == null ? 'Ajouter' : 'Enregistrer'),
        ),
      ],
    );
  }
}
