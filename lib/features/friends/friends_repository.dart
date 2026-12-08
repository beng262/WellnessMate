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
/// - `users/{uid}/blocked/{otherUid}`: people who can't ask or send again.
/// - `reports/{id}`: a friend or a note reported to the people who run the
///   app. Written once; read only in the Firebase console.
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

  /// Unfriends [other] and stops them asking again; anything they've sent
  /// that hasn't been read yet goes too. [name] is kept so the block can be
  /// found and lifted later.
  Future<void> block(String uid, String other, {required String name}) async {
    final batch = _db.batch();
    batch.set(_user(uid).collection('blocked').doc(other), {
      'name': name.length > 40 ? name.substring(0, 40) : name,
      'at': FieldValue.serverTimestamp(),
    });
    batch.delete(_user(uid).collection('friends').doc(other));
    batch.delete(_user(other).collection('friends').doc(uid));
    batch.delete(_user(uid).collection('friendRequests').doc(other));
    await batch.commit();
    final sent = await _user(uid).collection('cheers').where('fromUid', isEqualTo: other).get();
    for (final d in sent.docs) {
      await d.reference.delete();
    }
  }

  Future<void> unblock(String uid, String other) => _user(uid).collection('blocked').doc(other).delete();

  /// People blocked: their uid and the name they had.
  Stream<Map<String, String>> watchBlocked(String uid) => _user(uid)
      .collection('blocked')
      .snapshots()
      .map((snap) => {for (final d in snap.docs) d.id: d.data()['name'] as String? ?? 'Someone'});

  /// Tells the people who run the app about [about], with the [note] it's
  /// about if there is one.
  Future<void> report({required String from, required String about, required ReportReason reason, String? note}) {
    final text = note?.trim() ?? '';
    return _db.collection('reports').add({
      'from': from,
      'about': about,
      'reason': reason.name,
      if (text.isNotEmpty) 'text': text.length > 300 ? text.substring(0, 300) : text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Sends a prompt, with a [note] of up to [Cheer.maxNote] characters if
  /// there is one; or, for [Cheer.visit], your axolotl comes round.
  Future<void> cheer({
    required String from,
    required String fromName,
    required String to,
    required Cheer kind,
    String? note,
  }) {
    final text = note?.trim() ?? '';
    return _user(to).collection('cheers').add({
      'fromUid': from,
      'fromName': fromName,
      'kind': kind.name,
      if (text.isNotEmpty) 'note': text.length > Cheer.maxNote ? text.substring(0, Cheer.maxNote) : text,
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
    this.growth = 1,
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

  /// How grown up their axolotl is, so it visits at its own size.
  final double growth;

  factory FriendCard.of(UserProfile p, {required int streak, required int weekDays, double growth = 1}) => FriendCard(
    name: p.name.trim().split(RegExp(r'\s+')).first,
    petName: p.petName,
    morph: p.morph,
    outfit: p.outfit,
    room: p.room,
    streak: streak,
    weekDays: weekDays,
    growth: growth,
  );

  factory FriendCard.fromMap(Map<String, dynamic> d) => FriendCard(
    name: d['name'] is String ? d['name'] as String : '',
    petName: d['petName'] is String ? d['petName'] as String : UserProfile.defaultPetName,
    morph: AxoMorph.fromStored(d['morph'] is String ? d['morph'] as String : null),
    outfit: AxoOutfit.fromMap(d['outfit']),
    room: RoomSetup.fromMap(d['room']),
    streak: _number(d['streak'])?.toInt() ?? 0,
    weekDays: (_number(d['weekDays'])?.toInt() ?? 0).clamp(0, 7),
    growth: (_number(d['growth'])?.toDouble() ?? 1).clamp(0.0, 1.0),
  );

  Map<String, Object?> toMap() => {
    'name': name,
    'petName': petName,
    'morph': morph.name,
    'outfit': outfit.toMap(),
    'room': room.toMap(),
    'streak': streak,
    'weekDays': weekDays,
    'growth': growth,
  };

  /// A number, or null for anything else a card might hold.
  static num? _number(Object? value) => value is num && value.isFinite ? value : null;
}

/// Why someone or their note is being reported.
enum ReportReason {
  unkind('Unkind or hurtful'),
  spam('Spam, or the same thing over and over'),
  unsafe('Something unsafe'),
  other('Something else');

  const ReportReason(this.label);

  final String label;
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

/// Little things friends can send each other: a prompt, maybe with a note,
/// for friends near or far. A visit brings your axolotl round.
enum Cheer {
  hi('a hello', 'Hi!'),
  glad('a hello', "So glad you're here."),
  missedYou('a hug', 'Missed you!'),
  loveYou('a heart', 'Love you.'),
  wishYouWereHere('a wave', 'Wish you were here.'),
  bubble('a bubble', "Keep going, you've got this!"),
  heart('a heart', 'Thinking of you today.'),
  star('a star', 'So proud of you!'),
  visit('a visit', 'came round to visit!');

  const Cheer(this.label, this.message);

  final String label;
  final String message;

  /// The ones to pick from; a visit is sent by visiting.
  static const prompts = [hi, glad, missedYou, loveYou, wishYouWereHere, bubble, heart, star];

  /// The longest note that can go with one.
  static const maxNote = 140;
}

class ReceivedCheer {
  const ReceivedCheer({required this.id, required this.fromName, required this.kind, this.fromUid, this.note});

  final String id;
  final String? fromUid;
  final String fromName;
  final Cheer kind;
  final String? note;

  factory ReceivedCheer.fromMap(String id, Map<String, dynamic> d) => ReceivedCheer(
    id: id,
    fromUid: d['fromUid'] as String?,
    fromName: d['fromName'] as String? ?? 'A friend',
    kind: Cheer.values.asNameMap()[d['kind']] ?? Cheer.bubble,
    note: (d['note'] as String?)?.trim().isNotEmpty == true ? (d['note'] as String).trim() : null,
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

final blockedProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(friendsRepositoryProvider).watchBlocked(requireUid(ref)),
);

final cheersProvider = StreamProvider<List<ReceivedCheer>>(
  (ref) => ref.watch(friendsRepositoryProvider).watchCheers(requireUid(ref)),
);
