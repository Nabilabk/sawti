import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../data/models/child.dart';
import '../settings/settings_provider.dart';

/// Dans l'accueil parent, pour un enfant dont le questionnaire de réglages
/// n'a jamais été rempli : « Régler l'app pour Lina en 5 questions ».
///
/// Rien n'est imposé : « Plus tard » cache la carte pour cet enfant (sur
/// cet appareil). Le questionnaire reste dans la fiche de l'enfant.
class SetupSuggestionCard extends ConsumerStatefulWidget {
  const SetupSuggestionCard({super.key, required this.child});

  final Child child;

  /// Clé de préférence : carte cachée pour cet enfant.
  static String hiddenKey(String childId) => 'setup_suggest_hidden_$childId';

  @override
  ConsumerState<SetupSuggestionCard> createState() =>
      _SetupSuggestionCardState();
}

class _SetupSuggestionCardState extends ConsumerState<SetupSuggestionCard> {
  bool _hidden = false;

  bool _hiddenInPrefs() {
    try {
      return ref
              .read(sharedPreferencesProvider)
              .getBool(SetupSuggestionCard.hiddenKey(widget.child.id)) ??
          false;
    } catch (_) {
      return false;
    }
  }

  void _hide() {
    setState(() => _hidden = true);
    try {
      ref
          .read(sharedPreferencesProvider)
          .setBool(SetupSuggestionCard.hiddenKey(widget.child.id), true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden || _hiddenInPrefs()) return const SizedBox.shrink();
    final name = widget.child.firstName;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ParentCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconBadge(icon: Icons.tune_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'setup.suggest_title'.tr(args: [name]),
                        style: ParentTheme.body(16, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'setup.suggest_text'.tr(args: [name]),
                        style: ParentTheme.body(
                          14,
                          color: ParentColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: _hide,
                  child: Text('setup.suggest_later'.tr()),
                ),
                FilledButton.icon(
                  onPressed: () => context.push(
                    AppRoutes.smartSetup(childId: widget.child.id),
                  ),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text('setup.suggest_start'.tr()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
