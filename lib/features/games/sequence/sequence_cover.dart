import 'package:flutter/material.dart';

import '../../counting/train_widgets.dart';

/// Image du jeu « Remets dans l'ordre » : trois cases numérotées. Avec
/// [words] (« Range les mots ») : trois mots aux couleurs de leur rôle.
class SequenceCover extends StatelessWidget {
  const SequenceCover({super.key, this.words = false});

  final bool words;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FittedBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (number, color)
                in words
                    ? const [
                        (1, Color(0xFFE0A800)),
                        (2, Color(0xFF3E9A5A)),
                        (3, Color(0xFFE07B2E)),
                      ]
                    : const [
                        (1, TrainColors.amber),
                        (2, Color(0xFF3E8E52)),
                        (3, Color(0xFF3B7DB8)),
                      ])
              Container(
                width: words ? 54 : 64,
                height: words ? 40 : 64,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: color, width: 5),
                ),
                child: words
                    ? Container(
                        width: 28,
                        height: 7,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      )
                    : Text(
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
