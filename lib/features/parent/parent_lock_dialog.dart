import 'dart:math';

import 'package:flutter/material.dart';

/// Verrou parent : une addition tirée au hasard, par exemple « 7 + 5 = ? ».
/// Renvoie `true` seulement si la réponse est juste.
Future<bool> showParentLock(BuildContext context, {Random? random}) async {
  final unlocked = await showDialog<bool>(
    context: context,
    builder: (context) => _ParentLockDialog(random: random ?? Random()),
  );
  return unlocked ?? false;
}

class _ParentLockDialog extends StatefulWidget {
  const _ParentLockDialog({required this.random});

  final Random random;

  /// Les deux nombres sont entre [min] et [max].
  static const int min = 3;
  static const int max = 9;

  @override
  State<_ParentLockDialog> createState() => _ParentLockDialogState();
}

class _ParentLockDialogState extends State<_ParentLockDialog> {
  final _answer = TextEditingController();
  late final int _a = _draw();
  late final int _b = _draw();

  int _draw() {
    const span = _ParentLockDialog.max - _ParentLockDialog.min + 1;
    return _ParentLockDialog.min + widget.random.nextInt(span);
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(int.tryParse(_answer.text.trim()) == _a + _b);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Espace parent'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$_a + $_b = ?',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _answer,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(labelText: 'Réponse'),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Valider')),
      ],
    );
  }
}
