import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/pdf_preview_page.dart';
import 'card_sheet.dart';
import 'cards_pdf.dart';

/// Aperçu de la feuille de cartes, puis imprimer ou partager. Importé en
/// `deferred` : `pdf` et `printing` ne sont chargés qu'ici.
class CardsPreviewScreen extends StatelessWidget {
  const CardsPreviewScreen({super.key, required this.sheet, this.onPrinted});

  final CardSheet sheet;
  final VoidCallback? onPrinted;

  @override
  Widget build(BuildContext context) {
    return PdfPreviewPage(
      title: 'cards.preview'.tr(),
      fileName: 'cartes_sawti.pdf',
      hint: 'cards.scale'.tr(),
      onPrinted: onPrinted,
      create: () => buildCardsPdf(sheet),
    );
  }
}
