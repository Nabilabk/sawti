import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../app/parent_theme.dart';
import '../monitoring.dart';
import 'empty_state.dart';

/// Un PDF prêt, et ce qu'il faut dire au parent (images absentes…).
class PdfFile {
  const PdfFile(this.bytes, {this.warnings = const []});

  final Uint8List bytes;

  /// Textes déjà traduits.
  final List<String> warnings;
}

/// Aperçu d'un PDF A4, puis imprimer ou partager. À importer en
/// `deferred` : `pdf` et `printing` ne sont chargés qu'à ce moment.
class PdfPreviewPage extends StatefulWidget {
  const PdfPreviewPage({
    super.key,
    required this.title,
    required this.fileName,
    required this.create,
    this.hint = '',
    this.onPrinted,
  });

  final String title;

  /// Nom du fichier partagé, avec `.pdf`.
  final String fileName;

  /// Prépare le PDF ; appelé une seule fois.
  final Future<PdfFile> Function() create;

  /// Conseil affiché en haut (vide : rien).
  final String hint;

  /// Appelé une seule fois, au premier envoi vers l'imprimante ou une
  /// autre app.
  final VoidCallback? onPrinted;

  @override
  State<PdfPreviewPage> createState() => _PdfPreviewPageState();
}

class _PdfPreviewPageState extends State<PdfPreviewPage> {
  late final Future<PdfFile> _pdf = _create();
  bool _printedOnce = false;

  Future<PdfFile> _create() async {
    try {
      return await widget.create();
    } catch (error, stack) {
      Monitoring.reportError(error, stack, reason: 'Aperçu PDF');
      rethrow;
    }
  }

  void _printed() {
    if (_printedOnce) return;
    _printedOnce = true;
    widget.onPrinted?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: FutureBuilder<PdfFile>(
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
              if (widget.hint.isNotEmpty)
                _Hint(icon: Icons.info_outline_rounded, text: widget.hint),
              for (final warning in pdf.warnings)
                _Hint(
                  icon: Icons.warning_amber_rounded,
                  text: warning,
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
                  pdfFileName: widget.fileName,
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
