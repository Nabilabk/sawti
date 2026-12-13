import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// « 45 min », « 1 h », « 1 h 30 ».
String limitLabel(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return 'space.access.minutes'.tr(args: ['$m']);
  if (m == 0) return 'space.access.hours'.tr(args: ['$h']);
  return 'space.access.hours_minutes'.tr(
    args: ['$h', m.toString().padLeft(2, '0')],
  );
}

/// Un temps limite : « Aucun », des durées proposées, ou « Autre durée »
/// pour une durée libre (de [minMinutes] min à [maxMinutes] min).
class LimitPicker extends StatelessWidget {
  const LimitPicker({
    super.key,
    required this.value,
    required this.suggested,
    required this.onChanged,
  });

  /// `null` : pas de limite.
  final int? value;
  final List<int> suggested;
  final ValueChanged<int?> onChanged;

  static const int minMinutes = 5;
  static const int maxMinutes = 12 * 60;

  Future<void> _custom(BuildContext context) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => _LimitDialog(initial: value ?? 20),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    final custom = v != null && !suggested.contains(v);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: Text('space.access.no_limit'.tr()),
          selected: v == null,
          onSelected: (_) => onChanged(null),
        ),
        for (final minutes in suggested)
          ChoiceChip(
            label: Text(limitLabel(minutes)),
            selected: v == minutes,
            onSelected: (_) => onChanged(minutes),
          ),
        ChoiceChip(
          avatar: const Icon(Icons.edit_outlined, size: 18),
          label: Text(
            custom
                ? '${'space.access.custom_limit'.tr()} · ${limitLabel(v)}'
                : 'space.access.custom_limit'.tr(),
          ),
          selected: custom,
          onSelected: (_) => _custom(context),
        ),
      ],
    );
  }
}

class _LimitDialog extends StatefulWidget {
  const _LimitDialog({required this.initial});

  final int initial;

  @override
  State<_LimitDialog> createState() => _LimitDialogState();
}

class _LimitDialogState extends State<_LimitDialog> {
  late int _total = _clamp(widget.initial);

  static int _clamp(int minutes) =>
      minutes.clamp(LimitPicker.minMinutes, LimitPicker.maxMinutes);

  void _add(int minutes) => setState(() => _total = _clamp(_total + minutes));

  Widget _stepper(String unit, int value, int step) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        IconButton.filledTonal(
          tooltip: 'space.access.limit_more'.tr(),
          onPressed: _total < LimitPicker.maxMinutes ? () => _add(step) : null,
          icon: const Icon(Icons.add_rounded),
        ),
        Text('$value', style: textTheme.headlineMedium),
        Text(unit, style: textTheme.bodySmall),
        IconButton.filledTonal(
          tooltip: 'space.access.limit_less'.tr(),
          onPressed: _total > LimitPicker.minMinutes ? () => _add(-step) : null,
          icon: const Icon(Icons.remove_rounded),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('space.access.custom_limit_title'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _stepper('space.access.unit_hours'.tr(), _total ~/ 60, 60),
              const SizedBox(width: 24),
              _stepper('space.access.unit_minutes'.tr(), _total % 60, 5),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            limitLabel(_total),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _total),
          child: Text('space.access.custom_limit_apply'.tr()),
        ),
      ],
    );
  }
}
