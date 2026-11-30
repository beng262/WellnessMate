import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_repository.dart';
import 'auth_repository.dart';

/// Deletes the account and everything stored with it, as Google Play and the
/// App Store require apps with sign-up to offer.
///
/// Two steps, so the screen can close its confirmation dialog in between:
/// removing the sign-in account signs the user out and the app jumps to the
/// welcome screen straight away.
class AccountService {
  AccountService(this._auth, this._profiles);

  final AuthRepository _auth;
  final ProfileRepository _profiles;

  /// Step 1: confirms the password, then deletes every document. The password
  /// check comes first so a stale sign-in can't leave data half deleted.
  Future<void> deleteData({required String password}) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const AuthFailure('You need to be signed in to do that.');
    await _auth.reauthenticate(password);
    await _profiles.deleteAllData(uid);
  }

  /// Step 2: removes the sign-in account, which also signs out.
  Future<void> deleteSignIn() => _auth.deleteCurrentUser();
}

final accountServiceProvider = Provider<AccountService>(
  (ref) => AccountService(ref.watch(authRepositoryProvider), ref.watch(profileRepositoryProvider)),
);
