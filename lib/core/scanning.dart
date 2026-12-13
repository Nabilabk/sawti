import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/settings_provider.dart';

/// Accès par balayage, pour les enfants qui ont des difficultés motrices.
///
/// Un [ScanScope] entoure un écran (« Parler », « Ma journée », l'accueil,
/// « Je choisis », « D'abord / Ensuite »). Quand le parent a activé le
/// balayage, les [ScanTarget] de l'écran s'allument l'un après l'autre
/// (cadre épais coloré), une carte à la fois, dans le sens de lecture
/// (de haut en bas, puis de gauche à droite, ou de droite à gauche en
/// arabe). Un appui n'importe où sur
/// l'écran, la barre d'espace, Entrée ou un contacteur Bluetooth (qui
/// envoie une touche de clavier) choisit ce qui est allumé.
///
/// Sans balayage, [ScanScope] et [ScanTarget] ne changent rien.
class ScanScope extends ConsumerStatefulWidget {
  const ScanScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ScanScope> createState() => ScanScopeState();
}

/// Couleur du cadre de l'élément allumé : orange vif, visible sur les
/// fonds clairs et sombres.
const Color scanHighlightColor = Color(0xFFFF8F00);

class ScanScopeState extends ConsumerState<ScanScope> {
  final Set<ScanTargetState> _targets = {};

  /// Les éléments posés par-dessus toute l'app (le nuage du coin calme) :
  /// le balayage de l'écran affiché les allume aussi, en dernier.
  static final Set<ScanTargetState> _globals = {};

  /// L'élément global allumé (un seul pour toute l'app).
  static final ValueNotifier<Set<ScanTargetState>> _globalLit = ValueNotifier(
    {},
  );

  /// Zones qui restent touchables normalement (bouton parent...).
  final Set<_ScanExemptState> _exempt = {};

  bool _isExempt(Offset global) {
    for (final zone in _exempt) {
      final rect = zone.globalRect;
      if (rect != null && rect.contains(global)) return true;
    }
    return false;
  }

  /// L'élément allumé (un seul à la fois).
  final ValueNotifier<Set<ScanTargetState>> highlighted = ValueNotifier({});

  final FocusNode _focus = FocusNode(debugLabel: 'balayage');
  Timer? _timer;

  /// L'élément allumé (`null` : rien d'allumé).
  ScanTargetState? _current;

  /// Pour ne pas choisir deux fois de suite par un appui tremblé.
  DateTime _lastSelect = DateTime(0);

  bool get _enabled => ref.read(settingsProvider).balayage;

  void _register(ScanTargetState target) => _targets.add(target);

  /// Un élément quitte l'écran. Souvent pendant que Flutter range
  /// l'arbre des widgets : on ne redessine rien tout de suite.
  void _unregister(ScanTargetState target) {
    _targets.remove(target);
    if (_current == target) _current = null;
    if (highlighted.value.contains(target)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_disposed) return;
        highlighted.value = {...highlighted.value}..remove(target);
      });
    }
  }

  /// Vrai après [dispose] : les rappels en attente ne font plus rien.
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restart());
  }

  @override
  void dispose() {
    _disposed = true;
    if (_current != null && _globals.contains(_current)) _globalLit.value = {};
    _timer?.cancel();
    _focus.dispose();
    highlighted.dispose();
    super.dispose();
  }

  /// Recommence le balayage depuis le premier élément.
  void _restart() {
    if (_disposed) return;
    _timer?.cancel();
    _current = null;
    highlighted.value = {};
    _globalLit.value = {};
    if (!mounted || !_enabled) return;
    // Le clavier ou le contacteur doit arriver ici.
    if (_visible && !_focus.hasFocus) _focus.requestFocus();
    _resetTimer();
    _tick();
  }

  /// Vrai si l'écran est au premier plan (pas de fenêtre par-dessus).
  bool get _visible => ModalRoute.of(context)?.isCurrent ?? true;

  /// Les éléments affichés, dans l'ordre du balayage : ligne par ligne de
  /// haut en bas, puis dans le sens de lecture (de droite à gauche en
  /// arabe).
  List<ScanTargetState> _order() {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final items = <(ScanTargetState, Rect)>[];
    for (final target in _targets) {
      final rect = target.globalRect;
      if (rect != null && !rect.isEmpty) items.add((target, rect));
    }
    items.sort((a, b) => a.$2.top.compareTo(b.$2.top));
    final rows = <List<(ScanTargetState, Rect)>>[];
    for (final item in items) {
      final last = rows.isEmpty ? null : rows.last;
      // Même ligne : le haut est à moins de la moitié de la hauteur.
      if (last != null &&
          (item.$2.top - last.first.$2.top).abs() < last.first.$2.height / 2) {
        last.add(item);
      } else {
        rows.add([item]);
      }
    }
    return [
      for (final row in rows)
        for (final item
            in row..sort(
              (a, b) => rtl
                  ? b.$2.left.compareTo(a.$2.left)
                  : a.$2.left.compareTo(b.$2.left),
            ))
          item.$1,
      // Puis le nuage du coin calme (et les autres éléments globaux).
      for (final target in _globals)
        if (target.globalRect case final rect? when !rect.isEmpty) target,
    ];
  }

  void _show(ScanTargetState? target) {
    _current = target;
    highlighted.value = {?target};
    _globalLit.value = {
      if (target != null && _globals.contains(target)) target,
    };
    target?.ensureVisible(ref.read(settingsProvider).animationsActives);
  }

  /// Passe à la carte suivante (l'ordre est recalculé à chaque pas : des
  /// cartes ont pu apparaître ou disparaître).
  void _tick() {
    if (_disposed || !mounted || !_enabled || !_visible) return;
    final order = _order();
    if (order.isEmpty) return _show(null);
    final index = _current == null ? -1 : order.indexOf(_current!);
    _show(order[(index + 1) % order.length]);
  }

  /// L'enfant a appuyé (écran, espace, contacteur) : choisit ce qui est
  /// allumé.
  void select() {
    if (!_enabled || !_visible) return;
    final now = DateTime.now();
    if (now.difference(_lastSelect) < const Duration(milliseconds: 400)) {
      return;
    }
    _lastSelect = now;
    final target = _current;
    if (target == null || !target.mounted) return _restart();
    HapticFeedback.selectionClick();
    target.choose();
    // L'écran a pu changer : on recommence au début, à la prochaine image
    // (demandée, au cas où le choix ne redessine rien).
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _restart())
      ..scheduleFrame();
  }

  void _resetTimer() {
    _timer?.cancel();
    final seconds = ref.read(settingsProvider).vitesseBalayage;
    _timer = Timer.periodic(
      Duration(milliseconds: (seconds * 1000).round()),
      (_) => _tick(),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_enabled) return KeyEventResult.ignored;
    final keys = {
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.select,
      LogicalKeyboardKey.gameButtonA,
    };
    if (!keys.contains(event.logicalKey)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) select();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(settingsProvider.select((s) => s.balayage));
    // Réglage changé (activé, coupé, vitesse) : on recommence.
    ref.listen(
      settingsProvider.select((s) => (s.balayage, s.vitesseBalayage)),
      (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _restart();
      }),
    );
    return _ScanInherited(
      scope: this,
      child: Focus(
        focusNode: _focus,
        autofocus: enabled,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            widget.child,
            // Un appui n'importe où choisit l'élément allumé (les gestes
            // n'atteignent plus les boutons eux-mêmes).
            if (enabled)
              Positioned.fill(
                child: _Overlay(
                  exempt: _isExempt,
                  child: Semantics(
                    button: true,
                    label: 'settings.scanning'.tr(),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: select,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ScanInherited extends InheritedWidget {
  const _ScanInherited({required this.scope, required super.child});

  final ScanScopeState scope;

  @override
  bool updateShouldNotify(_ScanInherited oldWidget) => oldWidget.scope != scope;
}

/// Un élément qui peut être allumé par le balayage : [onSelect] est appelé
/// quand l'enfant le choisit. Sans [ScanScope] au-dessus (ou [onSelect]
/// `null`), il affiche seulement [child].
class ScanTarget extends StatefulWidget {
  const ScanTarget({
    super.key,
    required this.onSelect,
    required this.child,
    this.radius = 20,
    this.global = false,
  });

  final VoidCallback? onSelect;
  final Widget child;

  /// Élément posé par-dessus toute l'app, hors d'un [ScanScope] (le nuage
  /// du coin calme) : le balayage de l'écran affiché l'inclut.
  final bool global;

  /// Arrondi du cadre allumé.
  final double radius;

  @override
  State<ScanTarget> createState() => ScanTargetState();
}

class ScanTargetState extends State<ScanTarget> {
  ScanScopeState? _scope;

  /// Position de l'élément à l'écran (`null` s'il n'est pas affiché).
  Rect? get globalRect {
    if (!mounted) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void choose() => widget.onSelect?.call();

  void ensureVisible(bool animate) {
    if (!mounted) return;
    Scrollable.maybeOf(context)?.position.ensureVisible(
      context.findRenderObject()!,
      alignment: 0.5,
      duration: animate ? const Duration(milliseconds: 250) : Duration.zero,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.global) return _sync();
    final scope = context
        .dependOnInheritedWidgetOfExactType<_ScanInherited>()
        ?.scope;
    if (scope != _scope) {
      _scope?._unregister(this);
      _scope = scope;
      _sync();
    }
  }

  @override
  void didUpdateWidget(ScanTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.global) {
      if (widget.onSelect == null) {
        ScanScopeState._globals.remove(this);
      } else {
        ScanScopeState._globals.add(this);
      }
      return;
    }
    final scope = _scope;
    if (scope == null) return;
    if (widget.onSelect == null) {
      scope._unregister(this);
    } else {
      scope._register(this);
    }
  }

  @override
  void dispose() {
    _scope?._unregister(this);
    ScanScopeState._globals.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = _scope;
    if (scope == null && !widget.global) return widget.child;
    return ValueListenableBuilder<Set<ScanTargetState>>(
      valueListenable: widget.global
          ? ScanScopeState._globalLit
          : scope!.highlighted,
      child: widget.child,
      builder: (context, lit, child) {
        final on = lit.contains(this);
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            border: on
                ? Border.all(color: scanHighlightColor, width: 6)
                : Border.all(color: Colors.transparent, width: 0),
          ),
          child: child,
        );
      },
    );
  }
}

/// La couche qui reçoit les appuis du balayage, sauf sur les zones
/// [ScanExempt] (elles restent touchables normalement).
class _Overlay extends SingleChildRenderObjectWidget {
  const _Overlay({required this.exempt, super.child});

  final bool Function(Offset global) exempt;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOverlay(exempt);

  @override
  void updateRenderObject(BuildContext context, _RenderOverlay renderObject) {
    renderObject.exempt = exempt;
  }
}

class _RenderOverlay extends RenderProxyBox {
  _RenderOverlay(this.exempt);

  bool Function(Offset global) exempt;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (exempt(localToGlobal(position))) return false;
    return super.hitTest(result, position: position);
  }
}

/// Une zone que le balayage ne recouvre pas : elle reste touchable
/// normalement (le cadenas parent, le changement d'enfant).
class ScanExempt extends StatefulWidget {
  const ScanExempt({super.key, required this.child});

  final Widget child;

  @override
  State<ScanExempt> createState() => _ScanExemptState();
}

class _ScanExemptState extends State<ScanExempt> {
  ScanScopeState? _scope;

  Rect? get globalRect {
    if (!mounted) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context
        .dependOnInheritedWidgetOfExactType<_ScanInherited>()
        ?.scope;
    if (scope != _scope) {
      _scope?._exempt.remove(this);
      _scope = scope?.._exempt.add(this);
    }
  }

  @override
  void dispose() {
    _scope?._exempt.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
