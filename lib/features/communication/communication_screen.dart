import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/tts_service.dart';
import '../../data/models/pictogram.dart';
import '../../data/pictograms_data.dart';
import 'picto_tile.dart';

/// Tableau de communication : une barre de phrase en haut,
/// une grille de 3 colonnes avec les 20 pictogrammes en dessous.
class CommunicationScreen extends ConsumerStatefulWidget {
  const CommunicationScreen({super.key});

  @override
  ConsumerState<CommunicationScreen> createState() =>
      _CommunicationScreenState();
}

class _CommunicationScreenState extends ConsumerState<CommunicationScreen> {
  /// Langue de la voix et des mots : `fr` ou `ar`.
  String _language = 'fr';

  /// Les pictogrammes touchés, dans l'ordre.
  final List<Pictogram> _sentence = [];

  String _label(Pictogram p) => _language == 'ar' ? p.labelAr : p.labelFr;

  void _toggleLanguage() {
    setState(() => _language = _language == 'fr' ? 'ar' : 'fr');
  }

  void _addToSentence(Pictogram pictogram) {
    setState(() => _sentence.add(pictogram));
  }

  void _readSentence() {
    final text = _sentence.map(_label).join(' ');
    ref.read(ttsServiceProvider).speak(text, _language);
  }

  void _clearSentence() {
    setState(_sentence.clear);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parler'),
        actions: [
          Tooltip(
            message: 'Changer de langue',
            child: TextButton(
              onPressed: _toggleLanguage,
              child: Text(_language == 'fr' ? 'FR' : 'AR'),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _SentenceBar(
              sentence: _sentence,
              isArabic: _language == 'ar',
              onRead: _readSentence,
              onClear: _clearSentence,
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: pictograms.length,
                itemBuilder: (context, index) {
                  final pictogram = pictograms[index];
                  return PictoTile(
                    pictogram: pictogram,
                    language: _language,
                    onTap: () => _addToSentence(pictogram),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barre de phrase : les images choisies, puis « Lire » et « Effacer ».
class _SentenceBar extends StatelessWidget {
  const _SentenceBar({
    required this.sentence,
    required this.isArabic,
    required this.onRead,
    required this.onClear,
  });

  final List<Pictogram> sentence;
  final bool isArabic;
  final VoidCallback onRead;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final isEmpty = sentence.isEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppTheme.primary, width: 2),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 72,
            child: isEmpty
                ? Center(
                    child: Text(
                      'Touche une image',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: Colors.black45),
                    ),
                  )
                // En arabe, la phrase se lit de droite à gauche.
                : Directionality(
                    textDirection:
                        isArabic ? TextDirection.rtl : TextDirection.ltr,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: sentence.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) => Image.asset(
                        sentence[index].image,
                        width: 72,
                        height: 72,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: isEmpty ? null : onRead,
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Lire'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isEmpty ? null : onClear,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Effacer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}