import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/scanning.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/emergency_repository.dart';

/// Le bouton rouge « Ma carte » de l'enfant. Visible seulement si la fiche
/// d'urgence est remplie, et toujours accessible : accueil, « C'est fini
/// pour aujourd'hui » et « Bonne nuit ».
class MyCardButton extends ConsumerWidget {
  const MyCardButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
    if (childId == null) return const SizedBox.shrink();
    final card = ref.watch(emergencyCardProvider(childId)).value;
    if (card == null || card.isEmpty) return const SizedBox.shrink();
    // Toujours touchable, même en balayage : c'est un adulte qui l'ouvre.
    return ScanExempt(
      child: IconButton(
        tooltip: 'emergency.my_card'.tr(),
        icon: const Icon(Icons.badge_rounded),
        color: const Color(0xFFC62828),
        onPressed: () => context.push(AppRoutes.myCard),
      ),
    );
  }
}
