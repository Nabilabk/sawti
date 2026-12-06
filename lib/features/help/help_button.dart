import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../app/parent_theme.dart';
import '../../core/widgets/offline_banner.dart';
import 'help_screen.dart';
import 'help_topics.dart';

/// Bouton « ? » des écrans complexes : il ouvre une feuille avec les
/// étapes de l'écran, d'autres questions liées (repliées), et un lien vers
/// toutes les questions de l'écran « Aide ».
class HelpButton extends StatelessWidget {
  const HelpButton({super.key, required this.topic, this.related = const []});

  /// Le sujet principal de l'écran, déplié.
  final HelpTopic topic;

  /// Autres questions utiles sur cet écran, repliées sous les étapes.
  final List<HelpTopic> related;

  Future<void> _show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(topic.question, style: ParentTheme.display(19)),
              const SizedBox(height: 6),
              HelpSteps(topic: topic),
              if (related.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Divider(),
                for (final other in related)
                  HelpTopicTile(topic: other, padding: EdgeInsets.zero),
              ],
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text('help.close'.tr()),
                  ),
                  OutlinedButton.icon(
                    // Une page par-dessus l'écran actuel : marche aussi
                    // depuis les objectifs, ouverts sans le routeur.
                    onPressed: () {
                      final navigator = Navigator.of(context);
                      Navigator.of(sheetContext).pop();
                      navigator.push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ParentSpace(child: HelpScreen(open: topic)),
                        ),
                      );
                    },
                    icon: const Icon(Icons.help_center_outlined, size: 20),
                    label: Text('help.allQuestions'.tr()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'help.button'.tr(),
      icon: const Icon(Icons.help_outline),
      onPressed: () => _show(context),
    );
  }
}
