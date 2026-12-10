import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../app/parent_theme.dart';
import '../../core/monitoring.dart';
import '../../core/widgets/empty_state.dart';
import 'card_sheet.dart';
import 'cards_pdf.dart';

/// Aperçu de la feuille de cartes, puis imprimer ou partager. Importé en
/// `deferred` : `pdf` et `printing` ne sont chargés qu'ici.
class CardsPreviewScreen extends StatefulWidget {
  const CardsPreviewScreen({super.key, required this.sheet, this.onPrinted});

  final CardSheet sheet;

  /// Appelé une seule fois, au premier envoi vers l'imprimante ou une
  /// autre app.
  final VoidCallback? onPrinted;

  @override
  State<CardsPreviewScreen> createState() => _CardsPreviewScreenState();
}

class _CardsPreviewScreenState extends State<CardsPreviewScreen> {
  late final Future<CardsPdf> _pdf = _build();
  bool _counted = false;

  Future<CardsPdf> _build() async {
    try {
      return await buildCardsPdf(widget.sheet);
    } catch (error, stack) {
      Monitoring.reportError(error, stack, reason: 'Cartes à imprimer');
      rethrow;
    }
  }

  void _printed() {
    if (_counted) return;
    _counted = true;
    widget.onPrinted?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('cards.preview'.tr())),
      body: FutureBuilder<CardsPdf>(
        future: _pdf,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.error_outline,
              message: 'cards.error'.tr(),
            );
          }
          final pdf = snapshot.data;
          if (pdf == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Hint(icon: Icons.straighten_rounded, text: 'cards.scale'.tr()),
              if (pdf.missingImages > 0)
                _Hint(
                  icon: Icons.cloud_off_rounded,
                  text: 'cards.missing'.tr(args: ['${pdf.missingImages}']),
                  warning: true,
                ),
              Expanded(
                child: PdfPreview(
                  build: (_) => pdf.bytes,
                  initialPageFormat: PdfPageFormat.a4,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  maxPageWidth: 640,
                  pdfFileName: 'cartes_sawti.pdf',
                  onPrinted: (_) => _printed(),
                  onShared: (_) => _printed(),
                  loadingWidget: const CircularProgressIndicator(),
                  actionBarTheme: const PdfActionBarTheme(
                    backgroundColor: ParentColors.surface,
                    iconColor: ParentColors.ink,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text, this.warning = false});

  final IconData icon;
  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final color = warning ? ParentColors.amber : ParentColors.ink;
    return ColoredBox(
      color: warning ? ParentColors.amberSoft : ParentColors.accentSoft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: ParentTheme.body(14, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
