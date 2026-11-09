
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/local_cache.dart';
import '../../data/models/parent.dart';

/// Inscription, connexion et déconnexion des parents.
class AuthService {
  AuthService(this._auth, this._firestore, this._cache);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final LocalCache _cache;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<void> signUp(String email, String password, String name) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final parent = Parent(
      id: credential.user!.uid,
      name: name,
      email: email,
    );

    await _firestore
        .collection('parents')
        .doc(parent.id)
        .set(parent.toMap());
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Déconnecte le parent puis vide le cache Hive : le prochain parent
  /// connecté sur cet appareil ne voit rien de ses données.
  Future<void> signOut() async {
    await _auth.signOut();
    await _cache.clear();
  }

  Future<void> resetPassword(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  Future<Parent?> getParent(String id) async {
    final doc = await _firestore.collection('parents').doc(id).get();
    final data = doc.data();

    return data == null ? null : Parent.fromMap(doc.id, data);
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
    ref.watch(localCacheProvider),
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
