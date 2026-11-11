import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/soft_dialog.dart';
import '../../data/models/sticker.dart';

/// Message doux quand un nouvel autocollant est débloqué.
/// À appeler en fin de routine ou de jeu, avec ce que renvoie
/// `RewardsService.newlyUnlocked(before: ..., after: ...)`.
Future<void> showNewStickerDialog(BuildContext context, Sticker sticker) async {
  final language = context.locale.languageCode;
  await showSoftDialog(
    context: context,
    title: 'rewards.new_title'.tr(),
    message: 'rewards.new_message'.tr(
      namedArgs: {'name': sticker.name(language)},
    ),
    confirmLabel: 'rewards.ok'.tr(),
  );
}