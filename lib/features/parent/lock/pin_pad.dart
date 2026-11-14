import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pin_store.dart';

/// Clavier du code parent : 4 points, puis les chiffres 0 à 9.
///
/// Avec [shuffle], les chiffres changent de place à chaque ouverture :
/// un enfant qui regarde le doigt du parent ne peut pas refaire le même
/// geste. Pour remettre le clavier à zéro (et le remélanger), donnez-lui
/// une nouvelle `key`.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.onCompleted,
    this.shuffle = true,
    this.enabled = true,
    this.random,
  });

  /// Appelé dès que les 4 chiffres sont tapés.
  final ValueChanged<String> onCompleted;
  final bool shuffle;
  final bool enabled;
  final Random? random;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  late final List<int> _digits = _order();
  String _pin = '';

  List<int> _order() {
    final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0];
    if (widget.shuffle) digits.shuffle(widget.random ?? Random.secure());
    return digits;
  }

  void _tap(int digit) {
    if (_pin.length >= PinStore.length) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += '$digit');
    if (_pin.length == PinStore.length) widget.onCompleted(_pin);
  }

  void _erase() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = widget.enabled && _pin.length < PinStore.length;

    Widget key(int digit) => _PadButton(
      onPressed: enabled ? () => _tap(digit) : null,
      child: Text('$digit', style: Theme.of(context).textTheme.headlineSmall),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: '${_pin.length} / ${PinStore.length}',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < PinStore.length; i++)
                Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? colors.primary : null,
                    border: Border.all(color: colors.primary, width: 2),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var row = 0; row < 3; row++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var col = 0; col < 3; col++) key(_digits[row * 3 + col]),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: _PadButton.size + 2 * _PadButton.gap),
            key(_digits[9]),
            _PadButton(
              onPressed: widget.enabled && _pin.isNotEmpty ? _erase : null,
              tooltip: 'parent.lockErase'.tr(),
              child: const Icon(Icons.backspace_outlined),
            ),
          ],
        ),
      ],
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({
    required this.onPressed,
    required this.child,
    this.tooltip,
  });

  static const double size = 60;
  static const double gap = 6;

  final VoidCallback? onPressed;
  final Widget child;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox.square(
      dimension: size,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        onPressed: onPressed,
        child: child,
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(gap),
      child: tooltip == null
          ? button
          : Tooltip(message: tooltip, child: button),
    );
  }
}
