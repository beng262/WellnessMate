import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/auth_repository.dart';
import '../goals/goal.dart';
import '../goals/goal_repository.dart';
import 'user_profile.dart';

/// Every collection under `users/{uid}`. Account deletion walks this list,
/// so a new collection has to be added here too.
const userCollections = ['tasks', 'days', 'diary_entries'];

class ProfileRepository {
  ProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);

  /// Null when the profile doesn't exist. A "missing" answer that only comes
  /// from the device's cache is held back until the server confirms it, so a
  /// fresh install never mistakes an existing account for a new one.
  Stream<UserProfile?> watch(String uid) {
    return _user(uid).snapshots().where((doc) => doc.exists || !doc.metadata.isFromCache).map((doc) {
      final data = doc.data();
      return data == null ? null : UserProfile.fromMap(data);
    });
  }

  /// Creates the profile and the starter goals in one write.
  Future<void> create(String uid, UserProfile profile, {required String today}) {
    final batch = _db.batch();
    batch.set(_user(uid), {...profile.toMap(), 'createdAt': FieldValue.serverTimestamp()});
    // Fixed ids, so creating twice (say, an interrupted sign-up being
    // repaired at the same moment) overwrites instead of duplicating.
    for (final (i, title) in starterGoals.indexed) {
      final doc = _user(uid).collection('tasks').doc('starter-${i + 1}');
      final goal = Goal(id: doc.id, title: title, repeatsDaily: true, startDay: today);
      batch.set(doc, {...goal.toMap(), 'createdAt': FieldValue.serverTimestamp()});
    }
    return batch.commit();
  }

  Future<void> update(String uid, UserProfile profile) {
    return _user(uid).set(profile.toMap(), SetOptions(merge: true));
  }

  /// Deletes everything stored for [uid]. Runs before the sign-in account is
  /// removed, while the security rules still let this user write.
  Future<void> deleteAllData(String uid) async {
    for (final name in userCollections) {
      final collection = _user(uid).collection(name);
      while (true) {
        final page = await collection.limit(400).get();
        if (page.docs.isEmpty) break;
        final batch = _db.batch();
        for (final doc in page.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await _user(uid).delete();
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(firestoreProvider)),
);

final profileProvider = StreamProvider<UserProfile?>((ref) {
  return ref.watch(profileRepositoryProvider).watch(requireUid(ref));
});
