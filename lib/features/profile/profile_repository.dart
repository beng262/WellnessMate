import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/axo/axo_outfit.dart';
import '../auth/auth_repository.dart';
import '../care/care.dart';
import '../room/furniture.dart';
import '../shop/catalog.dart';
import '../goals/goal.dart';
import '../goals/goal_repository.dart';
import 'user_profile.dart';

/// Every collection under `users/{uid}`. Account deletion walks this list,
/// so a new collection has to be added here too.
const userCollections = ['tasks', 'days', 'diary_entries', 'friendRequests', 'cheers', 'drops', 'blocked'];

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

  /// Adds [item] to what's owned, under [id] if it's a second or third
  /// copy, and puts it on (or in the room) straight away; or, when given,
  /// saves [outfit] or [room] instead, such as a part just painted with a
  /// bought paint. Whether it's affordable is checked by the caller.
  Future<void> buy(String uid, ShopItem item, UserProfile current, {String? id, AxoOutfit? outfit, RoomSetup? room}) {
    return _user(uid).set({
      'owned': FieldValue.arrayUnion([id ?? item.id]),
      ..._use(item, current),
      'outfit': ?outfit?.toMap(),
      'room': ?room?.toMap(),
    }, SetOptions(merge: true));
  }

  /// Wears, places or switches to something already owned.
  Future<void> use(String uid, ShopItem item, UserProfile current) {
    return _user(uid).set(_use(item, current), SetOptions(merge: true));
  }

  /// Records that [need] was just looked after.
  Future<void> care(String uid, Need need) {
    return _user(uid).set({
      'care': {need.field: FieldValue.serverTimestamp()},
    }, SetOptions(merge: true));
  }

  Future<void> setOutfit(String uid, AxoOutfit outfit) {
    return _user(uid).set({'outfit': outfit.toMap()}, SetOptions(merge: true));
  }

  Future<void> setRoom(String uid, RoomSetup room) {
    return _user(uid).set({'room': room.toMap()}, SetOptions(merge: true));
  }

  Map<String, Object?> _use(ShopItem item, UserProfile current) => {
    // The sign-up colour is written too, so an older profile that never
    // stored one keeps its first colour as its own.
    if (item.morph != null) ...{'axoMorph': item.morph!.name, 'baseMorph': current.baseMorph.name},
    if (item.accessory != null) 'outfit': current.outfit.wearing(item.accessory!).toMap(),
    if (item.furniture != null) 'room': current.room.placing(item.furniture!).toMap(),
    if (item.style != null) 'room': current.room.styled(item.style!).toMap(),
  };

  /// Deletes everything stored for [uid]. Runs before the sign-in account is
  /// removed, while the security rules still let this user write.
  Future<void> deleteAllData(String uid) async {
    // Friends first: take yourself off each friend's list, then your code
    // and the card friends could see.
    final friends = await _user(uid).collection('friends').get();
    for (final f in friends.docs) {
      final batch = _db.batch();
      batch.delete(_db.collection('users').doc(f.id).collection('friends').doc(uid));
      batch.delete(f.reference);
      await batch.commit();
    }
    final code = (await _user(uid).get()).data()?['friendCode'];
    if (code is String) await _db.collection('friendCodes').doc(code).delete();
    await _db.collection('publicProfiles').doc(uid).delete();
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
