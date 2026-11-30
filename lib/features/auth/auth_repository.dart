import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// A sign-in or account problem, worded for the person using the app.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});

  final String message;
  final String? code;

  factory AuthFailure.from(Object error) {
    if (error is FirebaseAuthException) {
      return AuthFailure(_messageFor(error.code), code: error.code);
    }
    return const AuthFailure("Something went wrong. Try again in a moment.");
  }

  static String _messageFor(String code) {
    switch (code) {
      case 'invalid-email':
        return "That email address doesn't look right.";
      case 'user-disabled':
        return 'This account has been turned off.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return "That email and password don't match.";
      case 'email-already-in-use':
        return 'There is already an account with that email. Try signing in.';
      case 'weak-password':
        return 'Pick a longer password: at least 8 characters.';
      case 'too-many-requests':
        return 'Too many tries. Wait a few minutes and try again.';
      case 'network-request-failed':
        return "You're offline. Check your connection and try again.";
      case 'requires-recent-login':
        return 'For your safety, enter your password again first.';
      default:
        return 'Something went wrong. Try again in a moment.';
    }
  }

  @override
  String toString() => 'AuthFailure($code): $message';
}

class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<User> signIn({required String email, required String password}) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      return cred.user!;
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  Future<User> signUp({required String email, required String password, String? displayName}) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      if (displayName != null && displayName.isNotEmpty) {
        await cred.user!.updateDisplayName(displayName);
      }
      return cred.user!;
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  /// Confirms the password again. Firebase asks for this before deleting an
  /// account if the last sign-in wasn't recent.
  Future<void> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw const AuthFailure('You need to be signed in to do that.');
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } on FirebaseAuthException catch (e) {
      if (const {'wrong-password', 'invalid-credential', 'INVALID_LOGIN_CREDENTIALS'}.contains(e.code)) {
        throw AuthFailure("That password isn't right.", code: e.code);
      }
      throw AuthFailure.from(e);
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  Future<void> deleteCurrentUser() async {
    try {
      await _auth.currentUser?.delete();
    } catch (e) {
      throw AuthFailure.from(e);
    }
  }

  Future<void> signOut() => _auth.signOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(firebaseAuthProvider)),
);

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

/// The signed-in user's id, or null when signed out.
final currentUidProvider = Provider<String?>((ref) {
  final auth = ref.watch(authStateProvider);
  return switch (auth) {
    AsyncData(:final value) => value?.uid,
    _ => ref.watch(authRepositoryProvider).currentUser?.uid,
  };
});

/// For providers that only make sense inside the signed-in part of the app.
String requireUid(Ref ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw StateError('No signed-in user');
  return uid;
}
