import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Politique de confidentialité, en français ou en arabe selon l'app.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = [1, 2, 3, 4, 5, 6, 7];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text('about.privacy.title'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final n in _sections) ...[
              Text('about.privacy.s${n}_title'.tr(),
                  style: textTheme.titleMedium),
              const SizedBox(height: 6),
              Text('about.privacy.s${n}_body'.tr()),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}