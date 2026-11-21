import 'package:flutter/material.dart';
import 'pop_on_tap.dart';

/// Carte aux coins arrondis, avec les couleurs du thème.
/// Si [onTap] est fourni, toute la carte est touchable.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);

        final card = Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
    // Seules les cartes qu'on peut toucher ont l'effet « pop ».
    return onTap == null ? card : PopOnTap(child: card);
  }
}