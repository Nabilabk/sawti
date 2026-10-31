import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/parent.dart';

/// Inscription, connexion et déconnexion des parents.
class AuthService {
  AuthService(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// Émet l'utilisateur connecté, ou `null` après une déconnexion.
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Crée le compte puis le document `parents/{uid}` dans Firestore.
  Future<void> signUp(String email, String password, String name) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final parent = Parent(id: credential.user!.uid, name: name, email: email);
    await _firestore.collection('parents').doc(parent.id).set(parent.toMap());
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> signOut() => _auth.signOut();

  /// Envoie un email pour choisir un nouveau mot de passe.
  Future<void> resetPassword(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  /// Lit le document `parents/{id}`, ou `null` s'il n'existe pas.
  Future<Parent?> getParent(String id) async {
    final doc = await _firestore.collection('parents').doc(id).get();
    final data = doc.data();
    return data == null ? null : Parent.fromMap(doc.id, data);
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(FirebaseAuth.instance, FirebaseFirestore.instance);
});

/// L'utilisateur connecté, ou `null`.
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

/// Le profil Firestore du parent connecté, ou `null`.
final currentParentProvider = FutureProvider<Parent?>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return ref.watch(authServiceProvider).getParent(user.uid);
});

/// Message en français pour une erreur de connexion ou d'inscription.
String authErrorMessage(Object error) {
  if (error is! FirebaseAuthException) {
    return 'Une erreur est survenue. Réessayez.';
  }
  switch (error.code) {
    case 'email-already-in-use':
      return 'Cet email est déjà utilisé.';
    case 'weak-password':
      return 'Mot de passe trop court (6 caractères minimum).';
    case 'invalid-email':
      return 'Adresse email invalide.';
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'Email ou mot de passe incorrect.';
    case 'too-many-requests':
      return 'Trop de tentatives. Réessayez dans quelques minutes.';
    case 'network-request-failed':
      return 'Pas de connexion internet.';
    case 'operation-not-allowed':
      return 'La connexion par email n\'est pas activée dans Firebase.';
    default:
      return 'Une erreur est survenue. Réessayez.';
  }
}

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Entrez votre email.';
  if (!email.contains('@')) return 'Adresse email invalide.';
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Entrez votre mot de passe.';
  if (value.length < 6) {
    return 'Mot de passe trop court (6 caractères minimum).';
  }
  return null;
}
