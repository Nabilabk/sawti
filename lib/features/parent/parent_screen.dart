import 'package:flutter/material.dart';

/// Espace parent (écran vide, à compléter par Nabila).
class ParentScreen extends StatelessWidget {
  const ParentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Espace parent')),
      body: const SizedBox.shrink(),
    );
  }
}
