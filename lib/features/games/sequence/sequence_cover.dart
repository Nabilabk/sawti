import 'package:flutter/material.dart';

import '../../counting/train_widgets.dart';

/// Image du jeu « Remets dans l'ordre » : trois cases numérotées.
class SequenceCover extends StatelessWidget {
  const SequenceCover({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FittedBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (number, color) in const [
              (1, TrainColors.amber),
              (2, Color(0xFF3E8E52)),
              (3, Color(0xFF3B7DB8)),
            ])
              Container(
                width: 64,
                height: 64,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: color, width: 5),
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 34,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
