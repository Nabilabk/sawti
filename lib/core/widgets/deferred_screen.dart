import 'package:flutter/material.dart';

/// Un écran lourd (statistiques, PDF, histoires) chargé seulement quand on
/// l'ouvre : son code est dans une bibliothèque importée avec
/// `deferred as`, et [load] appelle son `loadLibrary()`.
///
/// Sur le web, le code arrive alors dans un fichier à part ; sur Android,
/// tout reste dans l'app mais n'est initialisé qu'à l'ouverture.
class DeferredScreen extends StatefulWidget {
  const DeferredScreen({super.key, required this.load, required this.builder});

  final Future<void> Function() load;

  /// Construit l'écran une fois la bibliothèque chargée.
  final Widget Function() builder;

  @override
  State<DeferredScreen> createState() => _DeferredScreenState();
}

class _DeferredScreenState extends State<DeferredScreen> {
  late final Future<void> _loading = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasError) {
          return widget.builder();
        }
        return Scaffold(
          body: Center(
            child: snapshot.hasError
                ? const Icon(Icons.error_outline, size: 48)
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
