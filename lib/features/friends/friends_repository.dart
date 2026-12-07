import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/providers.dart';
import '../auth/auth_repository.dart';
import '../profile/user_profile.dart';
import '../room/furniture.dart';

/// Friends see each other's axolotl and room and send little cheers. Nothing
/// else is shared: no goals, no diary, no email.
///
/// Layout:
/// - `friendCodes/{code}` → `{uid}`, so a code can be typed in to find you.
/// - `publicProfiles/{uid}`: what friends see. Readable only by friends.
/// - `users/{uid}/friendRequests/{fromUid}`, `users/{uid}/friends/{friendUid}`
///   and `users/{uid}/cheers/{id}`.
class FriendsRepository {
  FriendsRepository(this._db);

  final FirebaseFirestore _db;

  /// No 0/O, 1/I/L: easy to read out and type.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const codeLength = 6;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);

  static String normalise(String code) => code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  /// Your friend code, made the first time it's asked for.
  Future<String> ensureCode(String uid, String? existing) async {
    if (existing != null) return existing;
    final rng = math.Random.secure();
    for (var attempt = 0; attempt < 6; attempt++) {
      final code = List.generate(codeLength, (_) => _alphabet[rng.nextInt(_alphabet.length)]).join();
      final ref = _db.collection('friendCodes').doc(code);
      // The rules refuse to overwrite a code someone else holds, so a clash
      // fails here and the next attempt tries another.
      try {
        if ((await ref.get()).exists) continue;
        await ref.set({'uid': uid});
        await _user(uid).set({'friendCode': code}, SetOptions(merge: true));
        return code;
      } on FirebaseException catch (e) {
        debugPrint('Friend code $code: ${e.code}');
        continue;
      }
    }
    throw StateError('Could not make a friend code');
  }

  /// Who a code belongs to, or null.
  Future<String?> lookup(String code) async {
    final doc = await _db.collection('friendCodes').doc(normalise(code)).get();
    return doc.data()?['uid'] as String?;
  }

  /// Keeps what friends see up to date.
  Future<void> publish(String uid, FriendCard card) {
    return _db.collection('publicProfiles').doc(uid).set({
      ...card.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> sendRequest({required String from, required FriendCard card, required String to}) {
    return _user(to).collection('friendRequests').doc(from).set({
      'name': card.name,
      'petName': card.petName,
      'morph': card.morph.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Both people's friend lists get each other, and the request goes away.
  Future<void> accept(String uid, String from) {
    final batch = _db.batch();
    final since = {'since': FieldValue.serverTimestamp()};
    batch.set(_user(uid).collection('friends').doc(from), since);
    batch.set(_user(from).collection('friends').doc(uid), since);
    batch.delete(_user(uid).collection('friendRequests').doc(from));
    return batch.commit();
  }

  Future<void> decline(String uid, String from) => _user(uid).collection('friendRequests').doc(from).delete();

  Future<void> unfriend(String uid, String friend) {
    final batch = _db.batch();
    batch.delete(_user(uid).collection('friends').doc(friend));
    batch.delete(_user(friend).collection('friends').doc(uid));
    return batch.commit();
  }

  Future<void> cheer({required String from, required String fromName, required String to, required Cheer kind}) {
    return _user(to).collection('cheers').add({
      'fromUid': from,
      'fromName': fromName,
      'kind': kind.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearCheer(String uid, String id) => _user(uid).collection('cheers').doc(id).delete();

  Stream<List<FriendRequest>> watchRequests(String uid) => _user(uid)
      .collection('friendRequests')
      .snapshots()
      .map(
        (snap) => [for (final d in snap.docs) FriendRequest.fromMap(d.id, d.data())],
      );

  Stream<List<String>> watchFriendIds(String uid) =>
      _user(uid).collection('friends').snapshots().map((snap) => [for (final d in snap.docs) d.id]);

  Stream<FriendCard?> watchCard(String uid) => _db
      .collection('publicProfiles')
      .doc(uid)
      .snapshots()
      .map((d) => d.data() == null ? null : FriendCard.fromMap(d.data()!));

  Stream<List<ReceivedCheer>> watchCheers(String uid) => _user(uid)
      .collection('cheers')
      .snapshots()
      .map(
        (snap) => [for (final d in snap.docs) ReceivedCheer.fromMap(d.id, d.data())],
      );
}

/// What a friend can see of you.
class FriendCard {
  const FriendCard({
    required this.name,
    required this.petName,
    required this.morph,
    this.outfit = AxoOutfit.none,
    this.room = RoomSetup.starter,
    this.streak = 0,
    this.weekDays = 0,
  });

  /// First name only.
  final String name;
  final String petName;
  final AxoMorph morph;
  final AxoOutfit outfit;
  final RoomSetup room;
  final int streak;

  /// Days with something done (or rested) in the last seven.
  final int weekDays;

  factory FriendCard.of(UserProfile p, {required int streak, required int weekDays}) => FriendCard(
    name: p.name.trim().split(RegExp(r'\s+')).first,
    petName: p.petName,
    morph: p.morph,
    outfit: p.outfit,
    room: p.room,
    streak: streak,
    weekDays: weekDays,
  );

  factory FriendCard.fromMap(Map<String, dynamic> d) => FriendCard(
    name: d['name'] as String? ?? '',
    petName: d['petName'] as String? ?? UserProfile.defaultPetName,
    morph: AxoMorph.fromStored(d['morph'] as String?),
    outfit: AxoOutfit.fromMap(d['outfit']),
    room: RoomSetup.fromMap(d['room']),
    streak: (d['streak'] as num?)?.toInt() ?? 0,
    weekDays: (d['weekDays'] as num?)?.toInt() ?? 0,
  );

  Map<String, Object?> toMap() => {
    'name': name,
    'petName': petName,
    'morph': morph.name,
    'outfit': outfit.toMap(),
    'room': room.toMap(),
    'streak': streak,
    'weekDays': weekDays,
  };
}

class FriendRequest {
  const FriendRequest({required this.from, required this.name, required this.petName, required this.morph});

  final String from;
  final String name;
  final String petName;
  final AxoMorph morph;

  factory FriendRequest.fromMap(String from, Map<String, dynamic> d) => FriendRequest(
    from: from,
    name: d['name'] as String? ?? 'Someone',
    petName: d['petName'] as String? ?? UserProfile.defaultPetName,
    morph: AxoMorph.fromStored(d['morph'] as String?),
  );
}

/// Little things friends can send each other.
enum Cheer {
  bubble('a bubble', 'Keep going, you\'ve got this!'),
  heart('a heart', 'Thinking of you today.'),
  star('a star', 'So proud of you!');

  const Cheer(this.label, this.message);

  final String label;
  final String message;
}

class ReceivedCheer {
  const ReceivedCheer({required this.id, required this.fromName, required this.kind});

  final String id;
  final String fromName;
  final Cheer kind;

  factory ReceivedCheer.fromMap(String id, Map<String, dynamic> d) => ReceivedCheer(
    id: id,
    fromName: d['fromName'] as String? ?? 'A friend',
    kind: Cheer.values.asNameMap()[d['kind']] ?? Cheer.bubble,
  );
}

final friendsRepositoryProvider = Provider<FriendsRepository>((ref) => FriendsRepository(ref.watch(firestoreProvider)));

final friendRequestsProvider = StreamProvider<List<FriendRequest>>(
  (ref) => ref.watch(friendsRepositoryProvider).watchRequests(requireUid(ref)),
);

final friendIdsProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(friendsRepositoryProvider).watchFriendIds(requireUid(ref)),
);

final friendCardProvider = StreamProvider.family<FriendCard?, String>(
  (ref, uid) => ref.watch(friendsRepositoryProvider).watchCard(uid),
);

final cheersProvider = StreamProvider<List<ReceivedCheer>>(
  (ref) => ref.watch(friendsRepositoryProvider).watchCheers(requireUid(ref)),
);
