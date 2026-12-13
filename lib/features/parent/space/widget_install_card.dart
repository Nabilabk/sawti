import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../../app/parent_theme.dart';
import '../../../core/routine_widget.dart';
import '../../settings/settings_provider.dart';

/// Dans l'accueil parent (Android seulement) : « Ajouter le widget Ma
/// journée à l'écran d'accueil ». Si le lanceur du téléphone le permet,
/// Android affiche sa fenêtre « Ajouter » ; sinon, on explique comment
/// faire à la main (dont les téléphones Huawei, où l'appui long ne suffit
/// pas toujours).
class WidgetInstallCard extends ConsumerStatefulWidget {
  const WidgetInstallCard({super.key, this.force = false});

  /// Pour les tests : affiche la carte même hors d'Android.
  final bool force;

  /// Clé de préférence : carte cachée sur cet appareil.
  static const String hiddenKey = 'widget_install_hidden';

  @override
  ConsumerState<WidgetInstallCard> createState() => _WidgetInstallCardState();
}

class _WidgetInstallCardState extends ConsumerState<WidgetInstallCard> {
  bool _hidden = false;

  bool _hiddenInPrefs() {
    try {
      return ref
              .read(sharedPreferencesProvider)
              .getBool(WidgetInstallCard.hiddenKey) ??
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
          .setBool(WidgetInstallCard.hiddenKey, true);
    } catch (_) {}
  }

  /// Demande au lanceur d'ajouter le widget ; sinon, les étapes à la main.
  Future<void> _add() async {
    var asked = false;
    try {
      if (await HomeWidget.isRequestPinWidgetSupported() ?? false) {
        await HomeWidget.requestPinWidget(
          qualifiedAndroidName: RoutineWidget.androidProvider,
        );
        asked = true;
      }
    } catch (_) {}
    if (!mounted) return;
    if (asked) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('my_day.widget_pin_sent'.tr())));
    } else {
      await _showSteps(unsupported: true);
    }
  }

  Future<void> _showSteps({bool unsupported = false}) {
    final style = ParentTheme.body(14);
    Widget step(int n, String key) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: ParentColors.ink,
            child: Text(
              '$n',
              style: ParentTheme.body(
                12,
                weight: FontWeight.w700,
              ).copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(key.tr(), style: style)),
        ],
      ),
    );
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('my_day.widget_how_title'.tr()),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (unsupported) ...[
                Text('my_day.widget_pin_unsupported'.tr(), style: style),
                const SizedBox(height: 12),
              ],
              step(1, 'my_day.widget_how_1'),
              step(2, 'my_day.widget_how_2'),
              step(3, 'my_day.widget_how_3'),
              const SizedBox(height: 4),
              Text(
                'my_day.widget_how_huawei'.tr(),
                style: ParentTheme.body(13)
                    .copyWith(color: ParentColors.textMuted),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text('my_day.widget_how_ok'.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!(widget.force || RoutineWidget.supported)) {
      return const SizedBox.shrink();
    }
    if (_hidden || _hiddenInPrefs()) return const SizedBox.shrink();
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
                const IconBadge(icon: Icons.widgets_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'my_day.widget_card_title'.tr(),
                        style: ParentTheme.body(16, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'my_day.widget_card_text'.tr(),
                        style: ParentTheme.body(14)
                            .copyWith(color: ParentColors.textMuted),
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
                  child: Text('my_day.widget_card_hide'.tr()),
                ),
                TextButton(
                  onPressed: _showSteps,
                  child: Text('my_day.widget_card_how'.tr()),
                ),
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add_to_home_screen_rounded),
                  label: Text('my_day.widget_card_add'.tr()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
