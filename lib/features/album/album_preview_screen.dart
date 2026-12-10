import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/widgets/pdf_preview_page.dart';
import '../../data/models/child.dart';
import 'album_entries.dart';
import 'album_pdf.dart';

/// Aperçu de l'album souvenir, puis imprimer ou partager. Importé en
/// `deferred`.
class AlbumPreviewScreen extends StatelessWidget {
  const AlbumPreviewScreen({
    super.key,
    required this.child,
    required this.days,
    required this.arabicSentences,
  });

  final Child child;
  final List<AlbumDay> days;

  /// Phrase en français → la même en arabe.
  final Map<String, String> arabicSentences;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.languageCode;
    return PdfPreviewPage(
      title: 'album.export'.tr(),
      fileName: 'album_sawti.pdf',
      create: () => buildAlbumPdf(
        child: child,
        days: days,
        language: locale,
        arabicSentences: arabicSentences,
      ),
    );
  }
}
