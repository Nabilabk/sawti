import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

/// Le logo de Sawti pour les PDF imprimés : la version monochrome (encre
/// noire), lisible sur une imprimante noir et blanc. `null` si le fichier
/// ne peut pas être lu (le PDF est créé sans logo).
Future<pw.MemoryImage?> loadPdfLogo([AssetBundle? bundle]) async {
  try {
    final data = await (bundle ?? rootBundle).load(
      'assets/logo/logo_mono_512.png',
    );
    return pw.MemoryImage(data.buffer.asUint8List());
  } catch (error) {
    debugPrint('Logo du PDF illisible : $error');
    return null;
  }
}
