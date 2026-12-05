import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import 'guided_words.dart';
import 'sentence_state.dart';

/// Les touches du clavier : l'alphabet, dans l'ordre (plus facile à
/// trouver qu'un clavier d'ordinateur pour un enfant qui apprend).
const List<String> frenchKeys = [
  'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', //
  'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', //
  'É', 'È',
];

const List<String> arabicKeys = [
  'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', //
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي', //
  'أ', 'ة', 'ى', 'ء',
];

/// Un mot pour comparer : en minuscules, sans accents ; en arabe, sans les
/// formes de hamza ni l'article « ال ».
String normalizeWord(String word, String language) {
  var text = word.trim().toLowerCase();
  if (language == 'ar') {
    text = text
        .replaceAll(RegExp('[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    if (text.startsWith('ال') && text.length > 2) text = text.substring(2);
    return text;
  }
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
    'ç': 'c', 'œ': 'oe',
  };
  return text.split('').map((c) => accents[c] ?? c).join();
}

/// Les [count] pictogrammes dont le mot commence par [typed] : les mots
/// courts d'abord (« chat » avant « chaussures »), sans doublon.
List<Pictogram> suggestPictograms(
  String typed,
  List<Pictogram> all,
  String language, {
  int count = 3,
}) {
  final start = normalizeWord(typed, language);
  if (start.isEmpty) return const [];
  String label(Pictogram p) => language == 'ar' ? p.labelAr : p.labelFr;
  final seen = <String>{};
  final matches = [
    for (final p in all)
      if (normalizeWord(label(p), language).startsWith(start) &&
          seen.add(normalizeWord(label(p), language)))
        p,
  ]..sort((a, b) => label(a).length.compareTo(label(b).length));
  return matches.take(count).toList();
}

/// L'onglet « Écrire » de « Parler », pour les enfants qui commencent à
/// lire : un grand clavier de lettres, le mot tapé en grand, « Lire », et
/// 3 pictogrammes qui commencent par ces lettres (un appui les ajoute à la
/// phrase).
class WriteTab extends ConsumerStatefulWidget {
  const WriteTab({super.key, required this.language});

  final String language;

  @override
  ConsumerState<WriteTab> createState() => _WriteTabState();
}

class _WriteTabState extends ConsumerState<WriteTab> {
  /// Touches d'au moins 56 px.
  static const double minKey = 56;

  String _word = '';

  @override
  void didUpdateWidget(WriteTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Autre langue : autre clavier.
    if (oldWidget.language != widget.language) _word = '';
  }

  /// Ce que dit la voix : en minuscules (en majuscules, « CHAT » serait
  /// épelé).
  String get _spoken => _word.toLowerCase();

  void _type(String key) {
    setState(() => _word += key);
  }

  void _erase() {
    if (_word.isEmpty) return;
    setState(() => _word = _word.substring(0, _word.length - 1));
  }

  void _read() {
    if (_word.isEmpty) return;
    ref.read(ttsServiceProvider).speak(_spoken, widget.language);
  }

  void _add(Pictogram pictogram) {
    ref.read(sentenceProvider.notifier).add(pictogram);
    ref.read(voicePlayerProvider).speakPictogram(pictogram, widget.language);
    setState(() => _word = '');
  }

  @override
  Widget build(BuildContext context) {
    final language = widget.language;
    final keys = language == 'ar' ? arabicKeys : frenchKeys;
    final all = ref.watch(allPictogramsProvider);
    final suggestions = suggestPictograms(_word, all, language);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Le mot tapé, en grand.
          Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: trainCard(),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    label: _word.isEmpty
                        ? 'communication.write.empty'.tr()
                        : _spoken,
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          _word.isEmpty
                              ? 'communication.write.empty'.tr()
                              : _word,
                          style: _word.isEmpty
                              ? theme.textTheme.titleLarge?.copyWith(
                                  color: const Color(0xFF6B7682),
                                )
                              : const TextStyle(
                                  fontSize: 52,
                                  height: 1.3,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                  color: TrainColors.violetDeep,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                TrainRoundButton(
                  tooltip: 'communication.write.erase'.tr(),
                  icon: Icons.backspace_outlined,
                  onPressed: _word.isEmpty ? null : _erase,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TrainButton(
                  label: 'communication.write.read'.tr(),
                  icon: Icons.volume_up_rounded,
                  onPressed: _word.isEmpty ? null : _read,
                ),
              ),
              const SizedBox(width: 12),
              TrainButton(
                label: 'communication.write.clear'.tr(),
                icon: Icons.close_rounded,
                filled: false,
                onPressed: _word.isEmpty
                    ? null
                    : () => setState(() => _word = ''),
              ),
            ],
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'communication.write.suggestions'.tr(),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in suggestions)
                  WordTile(
                    key: ValueKey('suggestion_${p.id}'),
                    pictogram: p,
                    label: language == 'ar' ? p.labelAr : p.labelFr,
                    onTap: () => _add(p),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final width = constraints.maxWidth;
              final perRow = max(
                1,
                min(10, ((width + gap) / (minKey + 8 + gap)).floor()),
              );
              final size = max(
                minKey,
                min(84.0, (width - gap * (perRow - 1)) / perRow),
              );
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final key in keys)
                    _Key(
                      key: ValueKey('key_$key'),
                      letter: key,
                      size: size,
                      onTap: () => _type(key),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Une grande touche blanche.
class _Key extends StatelessWidget {
  const _Key({
    super.key,
    required this.letter,
    required this.size,
    required this.onTap,
  });

  final String letter;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: letter,
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        elevation: 1,
        shadowColor: TrainColors.violet.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: size * 0.48,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: TrainColors.violetDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
