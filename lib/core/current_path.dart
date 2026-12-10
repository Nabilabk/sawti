import 'package:go_router/go_router.dart';

/// Le chemin de l'écran en cours, pour les widgets posés au-dessus du
/// navigateur (`builder` de l'app, voir main.dart).
extension CurrentPath on GoRouter {
  /// `null` tant que le premier écran n'est pas ouvert : au démarrage, ces
  /// widgets sont construits avant, et `state` lèverait « No element ».
  String? get currentPath =>
      routerDelegate.currentConfiguration.isEmpty ? null : state.uri.path;
}
