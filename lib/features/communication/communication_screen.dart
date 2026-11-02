
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pictograms_data.dart';
import 'picto_tile.dart';

/// Tableau de communication : une grille de 3 colonnes avec les
/// 20 pictogrammes. Toucher une image fait dire le mot.
class CommunicationScreen extends ConsumerStatefulWidget {
  const CommunicationScreen({super.key});

  @override
  ConsumerState<CommunicationScreen> createState() =>
      _CommunicationScreenState();
}

class _CommunicationScreenState
    extends ConsumerState<CommunicationScreen> {
  /// Langue des mots et de la voix des pictogrammes : fr ou ar.
  String _language = 'fr';

  void _toggleLanguage() {
    setState(() {
      _language = _language == 'fr' ? 'ar' : 'fr';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('communication.title'.tr()),
        actions: [
          Tooltip(
            message: 'common.language'.tr(),
            child: TextButton(
              onPressed: _toggleLanguage,
              child: Text(_language == 'fr' ? 'FR' : 'AR'),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: pictograms.length,
          itemBuilder: (context, index) {
            return PictoTile(
              pictogram: pictograms[index],
              language: _language,
            );
          },
        ),
      ),
    );
  }
}
