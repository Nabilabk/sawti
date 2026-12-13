import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../data/models/sensory_settings.dart';

/// « 1,5 s » (virgule en français).
String scanSpeedLabel(BuildContext context, double seconds) {
  final whole = seconds == seconds.roundToDouble();
  var text = whole ? '${seconds.toInt()}' : seconds.toStringAsFixed(1);
  if (context.locale.languageCode == 'fr') text = text.replaceAll('.', ',');
  return 'settings.scanning_seconds'.tr(args: [text]);
}

/// Vitesse du balayage : 1, 2 ou 3 s proposés, ou « Autre » pour une
/// durée libre (de 0,5 à 10 s, par demi-seconde).
class ScanSpeedPicker extends StatelessWidget {
  const ScanSpeedPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final double value;
  final ValueChanged<double> onChanged;

  Future<void> _custom(BuildContext context) async {
    final picked = await showDialog<double>(
      context: context,
      builder: (_) => _ScanSpeedDialog(initial: value),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final suggested = SensorySettings.vitessesBalayage;
    final custom = !suggested.contains(value);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final seconds in suggested)
          ChoiceChip(
            label: Text(scanSpeedLabel(context, seconds)),
            selected: value == seconds,
            onSelected: (_) => onChanged(seconds),
          ),
        ChoiceChip(
          avatar: const Icon(Icons.tune_rounded, size: 18),
          label: Text(
            custom
                ? '${'settings.scanning_other'.tr()} · '
                      '${scanSpeedLabel(context, value)}'
                : 'settings.scanning_other'.tr(),
          ),
          selected: custom,
          onSelected: (_) => _custom(context),
        ),
      ],
    );
  }
}

class _ScanSpeedDialog extends StatefulWidget {
  const _ScanSpeedDialog({required this.initial});

  final double initial;

  @override
  State<_ScanSpeedDialog> createState() => _ScanSpeedDialogState();
}

class _ScanSpeedDialogState extends State<_ScanSpeedDialog> {
  late double _value = SensorySettings.vitesseValide(widget.initial);

  void _set(double v) =>
      setState(() => _value = SensorySettings.vitesseValide(v));

  @override
  Widget build(BuildContext context) {
    const min = SensorySettings.vitesseBalayageMin;
    const max = SensorySettings.vitesseBalayageMax;
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text('settings.scanning_custom_title'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'settings.scanning_custom_hint'.tr(),
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'settings.scanning_faster'.tr(),
                onPressed: _value > min ? () => _set(_value - 0.5) : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Text(
                  scanSpeedLabel(context, _value),
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium,
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'settings.scanning_slower'.tr(),
                onPressed: _value < max ? () => _set(_value + 0.5) : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          Slider(
            value: _value,
            min: min,
            max: max,
            divisions: ((max - min) * 2).round(),
            label: scanSpeedLabel(context, _value),
            onChanged: _set,
          ),
          Row(
            children: [
              Text('settings.scanning_faster'.tr(), style: textTheme.bodySmall),
              const Spacer(),
              Text('settings.scanning_slower'.tr(), style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _value),
          child: Text('settings.scanning_apply'.tr()),
        ),
      ],
    );
  }
}
