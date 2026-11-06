import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Minuteur visuel : un disque coloré qui se vide progressivement.
/// Pas de chiffres qui défilent, pas de bip. Devient vert une fois vide.
class VisualTimer extends StatefulWidget {
  const VisualTimer({
    super.key,
    required this.duration,
    this.paused = false,
    this.onFinished,
    this.size = 72,
  });

  /// Durée totale du minuteur, par exemple celle de l'étape en cours.
  final Duration duration;

  /// Mis en pause par le parent (voir [onFinished] : ne compte pas).
  final bool paused;

  /// Appelé une seule fois quand le disque est entièrement vide.
  final VoidCallback? onFinished;

  final double size;

  @override
  State<VisualTimer> createState() => _VisualTimerState();
}

class _VisualTimerState extends State<VisualTimer> {
  late Duration _remaining = widget.duration;
  Timer? _ticker;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(VisualTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _remaining = widget.duration;
      _finished = false;
      _restart();
    } else if (oldWidget.paused != widget.paused) {
      widget.paused ? _ticker?.cancel() : _restart();
    }
  }

  void _restart() {
    _ticker?.cancel();
    if (widget.paused || _finished) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final next = _remaining - const Duration(seconds: 1);
    setState(() => _remaining = next.isNegative ? Duration.zero : next);
    if (_remaining == Duration.zero && !_finished) {
      _finished = true;
      _ticker?.cancel();
      widget.onFinished?.call();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds;
    final value = totalMs == 0 ? 0.0 : _remaining.inMilliseconds / totalMs;
    final color = _finished ? Colors.green : AppTheme.primary;

    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: value.clamp(0, 1),
            strokeWidth: widget.size / 4,
            backgroundColor: color.withValues(alpha: 0.15),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
          if (widget.paused)
            Icon(
              Icons.pause_rounded,
              color: AppTheme.text,
              size: widget.size / 3,
            ),
        ],
      ),
    );
  }
}
