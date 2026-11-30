import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/child.dart';
import '../sync/sync_service.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Pourquoi un fichier ne peut pas être importé : `format` (pas un
/// fichier Sawti), `version` (fichier d'une version plus récente de l'app).
class BackupException implements Exception {
  const BackupException(this.reason);

  final String reason;

  String get messageKey => 'backup.error.$reason';

  @override
  String toString() => 'BackupException($reason)';
}

/// Le contenu d'une sauvegarde : le profil de l'enfant et ses
/// collections (id du document → données).
class ChildBackup {
  const ChildBackup({required this.child, required this.collections});

  static const String format = 'sawti-enfant';
  static const int version = 1;

  /// Les collections sauvegardées : nom dans Firestore → nom dans le
  /// fichier.
  static const Map<String, String> collectionNames = {
    'pictograms': 'pictogrammes',
    'routines': 'routines',
    'stories': 'histoires',
    'progress': 'progres',
  };

  /// Le document de l'enfant, sans les thérapeutes (ils ne suivent pas le
  /// profil sur un autre compte).
  final Map<String, dynamic> child;

  /// Nom Firestore de la collection → (id → données).
  final Map<String, Map<String, Map<String, dynamic>>> collections;

  String get firstName => child['firstName'] as String? ?? '';

  int count(String collection) => collections[collection]?.length ?? 0;

  /// Le fichier JSON (dates en ISO 8601 : `{"__date": "2026-11-20T..."}`).
  String toJson({DateTime? exportedAt}) {
    return const JsonEncoder.withIndent(' ').convert({
      'format': format,
      'version': version,
      'exporteLe': (exportedAt ?? DateTime.now()).toIso8601String(),
      'enfant': _encode(child),
      for (final MapEntry(key: name, value: fileName)
          in collectionNames.entries)
        fileName: _encode(collections[name] ?? const {}),
    });
  }

  /// Lit un fichier créé par [toJson]. Lève une [BackupException] si ce
  /// n'est pas une sauvegarde Sawti lisible.
  factory ChildBackup.fromJson(String text) {
    final Object? data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      throw const BackupException('format');
    }
    if (data is! Map || data['format'] != format || data['enfant'] is! Map) {
      throw const BackupException('format');
    }
    if ((data['version'] as num? ?? 0) > version) {
      throw const BackupException('version');
    }
    final child = Map<String, dynamic>.from(_decode(data['enfant']) as Map);
    if (child['firstName'] is! String) throw const BackupException('format');
    return ChildBackup(
      child: child,
      collections: {
        for (final MapEntry(key: name, value: fileName)
            in collectionNames.entries)
          name: {
            if (data[fileName] case final Map docs)
              for (final MapEntry(:key, :value) in docs.entries)
                if (value is Map)
                  '$key': Map<String, dynamic>.from(_decode(value) as Map),
          },
      },
    );
  }

  /// Les écritures qui recréent l'enfant sous `parents/{parentId}` avec
  /// l'id [childId] (un nouvel enfant : rien n'est écrasé). Les ids des
  /// documents sont gardés, pour que les routines retrouvent leurs
  /// pictogrammes et leurs histoires.
  List<WriteOp> restoreOps(String parentId, String childId) {
    final path = Collections.childPath(parentId, childId);
    return [
      WriteOp.set(path, {...child, 'therapeutes': <String>[]}),
      for (final MapEntry(key: name, value: docs) in collections.entries)
        for (final MapEntry(key: id, value: data) in docs.entries)
          WriteOp.set('$path/$name/$id', data),
    ];
  }

  static Object? _encode(Object? value) {
    if (value is Timestamp) return {'__date': value.toDate().toIso8601String()};
    if (value is DateTime) return {'__date': value.toIso8601String()};
    if (value is Map) {
      return {for (final e in value.entries) '${e.key}': _encode(e.value)};
    }
    if (value is List) return [for (final item in value) _encode(item)];
    return value;
  }

  static Object? _decode(Object? value) {
    if (value is Map) {
      if (value.length == 1 && value['__date'] is String) {
        final date = DateTime.tryParse(value['__date'] as String);
        if (date != null) return Timestamp.fromDate(date);
      }
      return {for (final e in value.entries) '${e.key}': _decode(e.value)};
    }
    if (value is List) return [for (final item in value) _decode(item)];
    return value;
  }
}

/// Export et import des données d'un enfant (fichier JSON).
class BackupService {
  BackupService(this._firestore, this.parentId, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final SyncService _sync;

  /// Lit le profil et les collections de [child] (depuis le serveur, ou
  /// depuis le cache de Firestore sans Internet).
  Future<ChildBackup> export(Child child) async {
    final path = Collections.childPath(parentId, child.id);
    final collections = <String, Map<String, Map<String, dynamic>>>{};
    for (final name in ChildBackup.collectionNames.keys) {
      try {
        final snapshot = await _firestore
            .collection('$path/$name')
            .get()
            .timeout(Timeouts.backup);
        collections[name] = {
          for (final doc in snapshot.docs) doc.id: doc.data(),
        };
      } catch (error) {
        debugPrint('Export de $name : $error');
        collections[name] = {};
      }
    }
    final profile = child.toMap()..remove('therapeutes');
    return ChildBackup(child: profile, collections: collections);
  }

  /// Recrée l'enfant de [backup] comme un nouvel enfant du parent
  /// connecté (marche aussi hors ligne). Renvoie son id.
  Future<String> import(ChildBackup backup) async {
    final childId = _firestore
        .collection('${Collections.parents}/$parentId/${Collections.children}')
        .doc()
        .id;
    await _sync.write(backup.restoreOps(parentId, childId));
    return childId;
  }
}

final backupServiceProvider = Provider<BackupService?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return BackupService(
    FirebaseFirestore.instance,
    user.uid,
    ref.watch(syncServiceProvider),
  );
});
