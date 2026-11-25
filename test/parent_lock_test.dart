import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/features/parent/auth_service.dart';
import 'package:autism_app/features/parent/lock/parent_lock_button.dart';
import 'package:autism_app/features/parent/lock/pin_pad.dart';
import 'package:autism_app/features/parent/lock/pin_store.dart';
import 'package:autism_app/features/parent/parent_lock_dialog.dart';

/// Verrou de l'espace parent : code à 4 chiffres, attente après 3
/// erreurs, clavier mélangé, cadenas à garder appuyé.
void main() {
  late DateTime now;
  late PinStore store;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  setUp(() {
    // Les traductions mises en cache par un test précédent ne se
    // rechargent pas dans le suivant.
    rootBundle.clear();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    now = DateTime(2026, 11, 14, 10);
    FlutterSecureStorage.setMockInitialValues({});
    store = PinStore(
      const FlutterSecureStorage(),
      legacy: SharedPreferencesAsync(),
      clock: () => now,
    );
  });

  group('PinStore', () {
    test('le bon code ouvre, sans garder le code en clair', () async {
      expect(await store.hasPin('p'), isFalse);
      await store.setPin('p', '4827');
      expect(await store.hasPin('p'), isTrue);
      expect(await store.check('p', '4827'), isA<PinAccepted>());

      final saved = await const FlutterSecureStorage().readAll();
      expect(saved, isNotEmpty);
      expect(saved.values.any((v) => v.contains('4827')), isFalse);
      // Plus rien dans les préférences, qui ne sont pas chiffrées.
      expect(await SharedPreferencesAsync().getKeys(), isEmpty);
    });

    test('code gardé après un redémarrage de l\'app', () async {
      await store.setPin('p', '4827');
      // Nouvelle instance, comme au prochain lancement.
      final restarted = PinStore(
        const FlutterSecureStorage(),
        legacy: SharedPreferencesAsync(),
        clock: () => now,
      );
      expect(await restarted.hasPin('p'), isTrue);
      expect(await restarted.check('p', '4827'), isA<PinAccepted>());
    });

    test('un ancien code (préférences) est repris, pas redemandé', () async {
      // Ce que gardait l'ancienne version : sel + empreinte SHA-256.
      final legacy = SharedPreferencesAsync();
      await legacy.setString('parent_pin_salt_p', 'sel');
      await legacy.setString(
        'parent_pin_hash_p',
        '${sha256.convert(utf8.encode('sel:4827'))}',
      );

      expect(await store.hasPin('p'), isTrue);
      expect(await store.check('p', '4827'), isA<PinAccepted>());
      expect(await legacy.getKeys(), isEmpty);
    });

    test('3 erreurs : 1 minute d\'attente, même avec le bon code', () async {
      await store.setPin('p', '4827');
      expect((await store.check('p', '0000') as PinRejected).triesLeft, 2);
      expect((await store.check('p', '1111') as PinRejected).triesLeft, 1);
      final locked = await store.check('p', '2222') as PinLocked;
      expect(locked.until, now.add(const Duration(minutes: 1)));

      expect(await store.check('p', '4827'), isA<PinLocked>());

      now = now.add(const Duration(minutes: 1, seconds: 1));
      expect(await store.lockedUntil('p'), isNull);
      expect(await store.check('p', '4827'), isA<PinAccepted>());
      // Le bon code remet le compteur à zéro.
      expect((await store.check('p', '0000') as PinRejected).triesLeft, 2);
    });

    test('l\'attente grandit : 1, 5, puis 15 minutes', () async {
      await store.setPin('p', '4827');
      final waits = <Duration>[];
      for (var series = 0; series < 4; series++) {
        PinCheck result = const PinAccepted();
        for (var i = 0; i < 3; i++) {
          result = await store.check('p', '0000');
        }
        final until = (result as PinLocked).until;
        waits.add(until.difference(now));
        now = until.add(const Duration(seconds: 1));
      }
      expect(waits, const [
        Duration(minutes: 1),
        Duration(minutes: 5),
        Duration(minutes: 15),
        Duration(minutes: 15),
      ]);
    });

    test('un code par compte, effacé avec le compte', () async {
      await store.setPin('a', '1111');
      await store.setPin('b', '2222');
      expect(await store.check('a', '2222'), isA<PinRejected>());
      expect(await store.check('b', '2222'), isA<PinAccepted>());
      await store.clear('a');
      expect(await store.hasPin('a'), isFalse);
      expect(await store.hasPin('b'), isTrue);
    });

    test('seulement 4 chiffres', () async {
      expect(PinStore.isValid('0123'), isTrue);
      expect(PinStore.isValid('123'), isFalse);
      expect(PinStore.isValid('12a4'), isFalse);
      expect(() => store.setPin('p', '12345'), throwsArgumentError);
    });
  });

  group('Clavier', () {
    List<String> order(WidgetTester tester) => tester
        .widgetList<OutlinedButton>(find.byType(OutlinedButton))
        .map((b) => b.child)
        .whereType<Text>()
        .map((t) => t.data!)
        .toList();

    testWidgets('chaque chiffre une fois, mélangé', (tester) async {
      await _pump(tester, PinPad(random: Random(1), onCompleted: (_) {}));
      final first = order(tester);
      expect(first.toSet(), {for (var d = 0; d < 10; d++) '$d'});
      expect(first, hasLength(10));

      await _pump(tester, PinPad(random: Random(2), onCompleted: (_) {}));
      expect(order(tester), isNot(first));
    });

    testWidgets('dans l\'ordre pour choisir le code', (tester) async {
      await _pump(tester, PinPad(shuffle: false, onCompleted: (_) {}));
      expect(order(tester), ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']);
    });
  });

  group('Saisie du code', () {
    testWidgets('mauvais code : essais restants affichés', (tester) async {
      await tester.runAsync(() => store.setPin('p', '4827'));
      await _pump(tester, _Opener(store: store));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      for (final digit in '0000'.split('')) {
        await tester.tap(find.widgetWithText(OutlinedButton, digit));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Code incorrect. Essais restants : 2'), findsOneWidget);
    });

    testWidgets('bon code : l\'espace s\'ouvre', (tester) async {
      await tester.runAsync(() => store.setPin('p', '4827'));
      await _pump(tester, _Opener(store: store));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      for (final digit in '4827'.split('')) {
        await tester.tap(find.widgetWithText(OutlinedButton, digit));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('result: ParentLockResult.unlocked'), findsOneWidget);
    });
  });

  group('Cadenas', () {
    testWidgets('appui court : seulement une aide', (tester) async {
      var unlocked = false;
      await _pump(
        tester,
        Scaffold(body: ParentLockButton(onUnlocked: () => unlocked = true)),
      );
      await tester.tap(find.byType(ParentLockButton));
      await tester.pump();
      expect(
        find.text('Espace parent : gardez le cadenas appuyé 3 secondes.'),
        findsOneWidget,
      );
      expect(unlocked, isFalse);
    });

    testWidgets('juste après le démarrage : le code est bien demandé', (
      tester,
    ) async {
      // La session n'est pas encore relue (currentUid vide), mais le
      // parent est connecté et a un code : pas d'entrée sans code.
      await tester.runAsync(() => store.setPin('p', '4827'));
      var unlocked = false;
      await _pump(
        tester,
        Scaffold(body: ParentLockButton(onUnlocked: () => unlocked = true)),
        auth: _RestoringSession('p'),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ParentLockButton)),
      );
      await tester.pump(const Duration(seconds: 3, milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pump();
      expect(find.byType(PinLockDialog), findsOneWidget);
      expect(unlocked, isFalse);
    });

    testWidgets('3 secondes appuyé : le verrou s\'ouvre', (tester) async {
      var unlocked = false;
      await _pump(
        tester,
        Scaffold(body: ParentLockButton(onUnlocked: () => unlocked = true)),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ParentLockButton)),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(unlocked, isFalse);
      await tester.pump(const Duration(seconds: 1, milliseconds: 100));
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pump();
      // Personne n'est connecté : l'écran de connexion fera office de
      // verrou.
      expect(unlocked, isTrue);
    });
  });
}

/// Ouvre le dialogue du code et affiche ce qu'il renvoie.
class _Opener extends StatefulWidget {
  const _Opener({required this.store});
  final PinStore store;

  @override
  State<_Opener> createState() => _OpenerState();
}

class _OpenerState extends State<_Opener> {
  ParentLockResult? _result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          TextButton(
            onPressed: () async {
              final result = await showDialog<ParentLockResult>(
                context: context,
                builder: (_) => PinLockDialog(uid: 'p', store: widget.store),
              );
              setState(() => _result = result);
            },
            child: const Text('open'),
          ),
          Text('result: $_result'),
        ],
      ),
    );
  }
}

/// Un parent connecté, dont la session n'est pas encore relue par
/// Firebase (premières secondes après le démarrage).
class _RestoringSession implements AuthService {
  _RestoringSession(this.uid);
  final String uid;

  @override
  String? get currentUid => null;

  @override
  Future<String?> restoredUid() async => uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Personne n'est connecté.
class _SignedOut implements AuthService {
  @override
  String? get currentUid => null;

  @override
  Future<String?> restoredUid() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  AuthService? auth,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [authServiceProvider.overrideWithValue(auth ?? _SignedOut())],
      child: EasyLocalization(
        supportedLocales: const [Locale('fr'), Locale('ar')],
        path: 'assets/translations',
        fallbackLocale: const Locale('fr'),
        startLocale: const Locale('fr'),
        saveLocale: false,
        useOnlyLangCode: true,
        assetLoader: const ModuleAssetLoader(),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: Material(child: Center(child: child)),
          ),
        ),
      ),
    ),
  );
  // Attend le chargement des traductions.
  for (var i = 0; i < 40; i++) {
    if (find.byWidget(child).evaluate().isNotEmpty) break;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
