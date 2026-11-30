import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/reminder_service.dart';
import '../../data/local/local_cache.dart';
import '../../data/models/parent.dart';
import 'lock/pin_store.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Inscription, connexion et déconnexion des parents.
class AuthService {
  AuthService(this._auth, this._firestore, this._cache, this._pins);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final LocalCache _cache;
  final PinStore _pins;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// L'identifiant du compte connecté sur l'appareil, ou `null`.
  String? get currentUid => _auth.currentUser?.uid;

  /// Comme [currentUid], mais attend que Firebase ait relu la session
  /// enregistrée : juste après le démarrage, [currentUid] peut encore
  /// être `null` alors que le parent est bien connecté.
  Future<String?> restoredUid() async =>
      (await _auth.authStateChanges().first)?.uid;

  /// Vérifie le mot de passe du compte connecté (il faut Internet).
  /// Lance une [FirebaseAuthException] s'il est faux.
  Future<User> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
    return user;
  }

  /// Crée le compte. Le profil va dans `parents/{uid}`, ou dans
  /// `therapists/{uid}` si [therapist] est vrai.
  Future<void> signUp(
    String email,
    String password,
    String name, {
    bool therapist = false,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final profile = Parent(id: credential.user!.uid, name: name, email: email);
    final collection = therapist ? 'therapists' : 'parents';

    await _firestore
        .collection(collection)
        .doc(profile.id)
        .set(profile.toMap());
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Déconnecte le parent puis vide le cache Hive : le prochain parent
  /// connecté sur cet appareil ne voit rien de ses données.
  ///
  /// Le code parent est gardé (un par compte) : en se reconnectant, le
  /// parent retrouve le même code au lieu d'en choisir un nouveau. Un autre
  /// parent sur ce téléphone a le sien. Il n'est effacé qu'avec le compte.
  Future<void> signOut() async {
    await _auth.signOut();
    await _cache.clear();
    await ReminderService.instance.cancelAll();
  }

  /// Supprime le compte du parent et toutes ses données : ses enfants
  /// avec leurs pictogrammes, routines et progrès (Firestore), ses fichiers
  /// (Storage), puis le compte lui-même (Authentication).
  ///
  /// Firebase demande une connexion récente pour supprimer un compte : le
  /// mot de passe est donc redemandé. Il faut Internet.
  Future<void> deleteAccount(String password) async {
    final user = await reauthenticate(password);
    final uid = user.uid;
    final parentDoc = _firestore.collection(Collections.parents).doc(uid);

    // 1. Firestore : tout ce qui est sous parents/{uid}.
    final refs = <DocumentReference>[];
    final children = await parentDoc.collection(Collections.children).get();
    for (final child in children.docs) {
      for (final name in const ['pictograms', 'routines', 'progress']) {
        final docs = await child.reference.collection(name).get();
        refs.addAll(docs.docs.map((doc) => doc.reference));
      }
      refs.add(child.reference);
    }
    refs.add(parentDoc);
    await _deleteAll(refs);

    // Invitations de thérapeute créées par le parent.
    await _tryDelete(() async {
      final invitations = await _firestore
          .collection(Collections.invitations)
          .where('parentId', isEqualTo: uid)
          .get();
      await _deleteAll(invitations.docs.map((doc) => doc.reference).toList());
    });

    // Profil thérapeute, si le compte en est un.
    await _tryDelete(
      () => _firestore.collection(Collections.therapists).doc(uid).delete(),
    );

    // 2. Storage : les fichiers du parent (voix enregistrées...).
    await _tryDelete(
      () => _deleteFolder(FirebaseStorage.instance.ref('parents/$uid')),
    );

    // 3. Authentication, puis le cache de l'appareil.
    await user.delete();
    await _pins.clear(uid);
    await _cache.clear();
    await ReminderService.instance.cancelAll();
  }

  /// Supprime par lots de 450 (Firestore refuse plus de 500 par lot).
  Future<void> _deleteAll(List<DocumentReference> refs) async {
    for (var start = 0; start < refs.length; start += 450) {
      final batch = _firestore.batch();
      for (final ref in refs.skip(start).take(450)) {
        batch.delete(ref);
      }
      await batch.commit();
    }
  }

  Future<void> _deleteFolder(Reference folder) async {
    final content = await folder.listAll();
    for (final file in content.items) {
      await file.delete();
    }
    for (final subfolder in content.prefixes) {
      await _deleteFolder(subfolder);
    }
  }

  /// Une étape facultative : son échec n'empêche pas la suppression.
  Future<void> _tryDelete(Future<void> Function() step) async {
    try {
      await step();
    } catch (error) {
      debugPrint('Suppression partielle : $error');
    }
  }

  Future<void> resetPassword(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  /// Le profil (nom, e-mail) de l'utilisateur : dans `parents/{id}`, ou
  /// dans `therapists/{id}` pour un thérapeute.
  Future<Parent?> getParent(String id) async {
    for (final collection in const ['parents', 'therapists']) {
      final doc = await _firestore.collection(collection).doc(id).get();
      final data = doc.data();
      if (data != null) return Parent.fromMap(doc.id, data);
    }
    return null;
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
    ref.watch(localCacheProvider),
    ref.watch(pinStoreProvider),
  );
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

final currentParentProvider = FutureProvider<Parent?>((ref) async {
  final user = ref.watch(authStateProvider).value;

  if (user == null) return null;

  return ref.watch(authServiceProvider).getParent(user.uid);
});

/// Le type de compte connecté.
enum UserRole { parent, therapist }

/// Le rôle de l'utilisateur connecté (`null` si personne n'est connecté) :
/// thérapeute s'il a un document `therapists/{uid}`, parent sinon. Gardé
/// sur l'appareil pour le retrouver sans Internet.
final userRoleProvider = FutureProvider<UserRole?>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  final prefs = SharedPreferencesAsync();
  final key = 'role_${user.uid}';
  try {
    final doc = await FirebaseFirestore.instance
        .collection(Collections.therapists)
        .doc(user.uid)
        .get()
        .timeout(Timeouts.request);
    final role = doc.exists ? UserRole.therapist : UserRole.parent;
    await prefs.setString(key, role.name);
    return role;
  } catch (error) {
    debugPrint('Rôle lu sur l\'appareil : $error');
    final saved = await prefs.getString(key);
    return saved == UserRole.therapist.name
        ? UserRole.therapist
        : UserRole.parent;
  }
});

/// Retourne la clé de traduction correspondant à une erreur Firebase.
String authErrorMessage(Object error) {
  if (error is! FirebaseAuthException) {
    return 'auth.unknownError';
  }

  switch (error.code) {
    case 'email-already-in-use':
      return 'auth.emailAlreadyInUse';

    case 'weak-password':
      return 'auth.passwordTooShort';

    case 'invalid-email':
      return 'auth.invalidEmail';

    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'auth.invalidCredentials';

    case 'too-many-requests':
      return 'auth.tooManyRequests';

    case 'network-request-failed':
      return 'auth.networkError';

    case 'operation-not-allowed':
      return 'auth.operationNotAllowed';

    default:
      return 'auth.unknownError';
  }
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';

  if (email.isEmpty) return 'auth.emailRequired';
  if (!email.contains('@')) return 'auth.invalidEmail';

  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'auth.passwordRequired';
  }

  if (value.length < 6) {
    return 'auth.passwordTooShort';
  }

  return null;
}
