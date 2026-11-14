import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../parent_lock_dialog.dart';

/// Le cadenas de l'accueil enfant. Il faut le garder appuyé 3 secondes
/// (un cercle se remplit) pour ouvrir le verrou parent : un enfant qui
/// tape au hasard n'y arrive pas. Un appui court affiche seulement une
/// aide pour le parent.
class ParentLockButton extends StatefulWidget {
  const ParentLockButton({super.key, required this.onUnlocked, this.color});

  static const Duration holdDuration = Duration(seconds: 3);

  final VoidCallback onUnlocked;
  final Color? color;

  @override
  State<ParentLockButton> createState() => _ParentLockButtonState();
}

class _ParentLockButtonState extends State<ParentLockButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: ParentLockButton.holdDuration,
  )..addStatusListener(_onStatus);

  bool _opening = false;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _open();
  }

  void _down(PointerDownEvent _) {
    if (!_opening) _hold.forward(from: 0);
  }

  void _up(PointerEvent _) {
    if (_opening) return;
    _hold.reset();
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('parent.lockHoldHint'.tr())));
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    HapticFeedback.mediumImpact();
    final unlocked = await showParentLock(context);
    _opening = false;
    if (!mounted) return;
    _hold.reset();
    if (unlocked) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      label: 'parent.title'.tr(),
      hint: 'parent.lockHoldHint'.tr(),
      // Lecteur d'écran : l'appui long ouvre directement le code.
      onLongPress: _open,
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: SizedBox.square(
          dimension: 48,
          child: AnimatedBuilder(
            animation: _hold,
            builder: (context, child) => Stack(
              alignment: Alignment.center,
              children: [
                if (_hold.value > 0)
                  SizedBox.square(
                    dimension: 40,
                    child: CircularProgressIndicator(
                      value: _hold.value,
                      strokeWidth: 3,
                      color: color,
                    ),
                  ),
                child!,
              ],
            ),
            child: Icon(Icons.lock_outline_rounded, color: color),
          ),
        ),
      ),
    );
  }
}
