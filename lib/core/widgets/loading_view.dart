import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_provider.dart';

/// Chargement calme. Animations coupées : un sablier fixe remplace le
/// cercle qui tourne.
class LoadingView extends ConsumerWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );

    return Center(
      child: animated
          ? const CircularProgressIndicator()
          : Icon(
              Icons.hourglass_empty,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
    );
  }
}