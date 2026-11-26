import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Résultat d'une saisie du code parent.
sealed class PinCheck {
  const PinCheck();
}

/// Code juste : l'espace parent s'ouvre.
class PinAccepted extends PinCheck {
  const PinAccepted();
}

/// Code faux : il reste [triesLeft] essais avant l'attente.
class PinRejected extends PinCheck {
  const PinRejected(this.triesLeft);
  final int triesLeft;
}

/// Trop d'essais : plus de saisie possible avant [until].
class PinLocked extends PinCheck {
  const PinLocked(this.until);
  final DateTime until;
}

/// Code parent à 4 chiffres, gardé sur l'appareil, un par compte.
///
/// - Le code est choisi une seule fois : il reste sur le téléphone après
///   un redémarrage et après une déconnexion (un code par compte) ;
///   il n'est effacé qu'avec le compte.
/// - Il n'est jamais enregistré en clair : seulement son empreinte
///   SHA-256, avec un sel tiré au hasard, dans le stockage sécurisé du
///   téléphone (Keystore sur Android, Keychain sur iOS).
/// - Après 3 erreurs, il faut attendre 1 minute, puis 5, puis 15. Le
///   compteur est enregistré : fermer l'app ne le remet pas à zéro.
class PinStore {
  PinStore(
    this._storage, {
    this._legacy,
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final FlutterSecureStorage _storage;

  /// Les anciennes versions gardaient le code dans les préférences : il
  /// est déplacé dans le stockage sécurisé à la première lecture.
  final SharedPreferencesAsync? _legacy;
  final DateTime Function() _clock;
  final Random _random;

  static const int length = 4;
  static const int triesBeforeLock = 3;

  /// Attente après chaque série de 3 erreurs (la dernière se répète).
  static const List<Duration> lockDurations = [
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  String _hashKey(String uid) => 'parent_pin_hash_$uid';
  String _saltKey(String uid) => 'parent_pin_salt_$uid';
  String _failsKey(String uid) => 'parent_pin_fails_$uid';
  String _lockedKey(String uid) => 'parent_pin_locked_until_$uid';

  static bool isValid(String pin) =>
      pin.length == length && RegExp(r'^\d+$').hasMatch(pin);

  Future<bool> hasPin(String uid) async {
    await _migrate(uid);
    return await _storage.read(key: _hashKey(uid)) != null;
  }

  /// Enregistre un nouveau code et remet les erreurs à zéro.
  Future<void> setPin(String uid, String pin) async {
    if (!isValid(pin)) throw ArgumentError.value(pin, 'pin');
    final salt = base64Url.encode(
      List<int>.generate(16, (_) => _random.nextInt(256)),
    );
    await _storage.write(key: _saltKey(uid), value: salt);
    await _storage.write(key: _hashKey(uid), value: _hash(salt, pin));
    await _resetFailures(uid);
  }

  /// La fin de l'attente en cours, ou `null` si la saisie est possible.
  Future<DateTime?> lockedUntil(String uid) async {
    final ms = int.tryParse(await _storage.read(key: _lockedKey(uid)) ?? '');
    if (ms == null) return null;
    final until = DateTime.fromMillisecondsSinceEpoch(ms);
    return until.isAfter(_clock()) ? until : null;
  }

  Future<PinCheck> check(String uid, String pin) async {
    await _migrate(uid);
    final locked = await lockedUntil(uid);
    if (locked != null) return PinLocked(locked);

    final salt = await _storage.read(key: _saltKey(uid));
    final hash = await _storage.read(key: _hashKey(uid));
    if (salt != null && hash != null && _hash(salt, pin) == hash) {
      await _resetFailures(uid);
      return const PinAccepted();
    }

    final previous = int.tryParse(
      await _storage.read(key: _failsKey(uid)) ?? '',
    );
    final fails = (previous ?? 0) + 1;
    await _storage.write(key: _failsKey(uid), value: '$fails');
    if (fails % triesBeforeLock != 0) {
      return PinRejected(triesBeforeLock - fails % triesBeforeLock);
    }
    final series = fails ~/ triesBeforeLock - 1;
    final wait = lockDurations[min(series, lockDurations.length - 1)];
    final until = _clock().add(wait);
    await _storage.write(
      key: _lockedKey(uid),
      value: '${until.millisecondsSinceEpoch}',
    );
    return PinLocked(until);
  }

  /// Efface le code (compte supprimé).
  Future<void> clear(String uid) async {
    await _storage.delete(key: _hashKey(uid));
    await _storage.delete(key: _saltKey(uid));
    await _resetFailures(uid);
    await _clearLegacy(uid);
  }

  Future<void> _resetFailures(String uid) async {
    await _storage.delete(key: _failsKey(uid));
    await _storage.delete(key: _lockedKey(uid));
  }

  /// Déplace un code des anciennes préférences vers le stockage sécurisé :
  /// le parent ne doit pas le choisir une deuxième fois après la mise à jour.
  Future<void> _migrate(String uid) async {
    final legacy = _legacy;
    if (legacy == null) return;
    final hash = await legacy.getString(_hashKey(uid));
    final salt = await legacy.getString(_saltKey(uid));
    if (hash == null || salt == null) return;
    if (await _storage.read(key: _hashKey(uid)) == null) {
      await _storage.write(key: _saltKey(uid), value: salt);
      await _storage.write(key: _hashKey(uid), value: hash);
    }
    await _clearLegacy(uid);
  }

  Future<void> _clearLegacy(String uid) async {
    final legacy = _legacy;
    if (legacy == null) return;
    for (final key in [
      _hashKey(uid),
      _saltKey(uid),
      _failsKey(uid),
      _lockedKey(uid),
    ]) {
      await legacy.remove(key);
    }
  }

  static String _hash(String salt, String pin) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();
}

final pinStoreProvider = Provider<PinStore>(
  (ref) =>
      PinStore(const FlutterSecureStorage(), legacy: SharedPreferencesAsync()),
);
