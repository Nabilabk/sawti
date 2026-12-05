import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_provider.dart';

/// Le mot écrit sous un pictogramme dans l'espace enfant. Réglage
/// « Pictogrammes seuls » : il n'est pas affiché (la voix et TalkBack
/// disent toujours le mot). À utiliser à la place de `Text` partout où un
/// mot accompagne une image pour l'enfant.
class PictoLabel extends ConsumerWidget {
  const PictoLabel(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 1,
    this.textAlign = TextAlign.center,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextAlign textAlign;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(settingsProvider.select((s) => s.pictosSeuls));
    if (hidden) return const SizedBox.shrink();
    return Text(
      text,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      style: style,
    );
  }
}
