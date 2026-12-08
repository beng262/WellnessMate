import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../care/care.dart';
import '../room/furniture.dart';

/// Stored at `users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.name,
    required this.petName,
    required this.morph,
    AxoMorph? baseMorph,
    this.birthday,
    this.gender,
    this.createdAt,
    this.outfit = AxoOutfit.none,
    this.room = RoomSetup.starter,
    this.owned = const {},
    this.care = CareState.fresh,
    this.friendCode,
  }) : baseMorph = baseMorph ?? morph;

  static const defaultPetName = 'Axo';
  static const maxNameLength = 40;
  static const maxPetNameLength = 24;

  final String name;
  final String petName;
  final AxoMorph morph;

  /// The colour chosen at sign-up: always yours, while every other colour
  /// comes from the market.
  final AxoMorph baseMorph;
  final DateTime? birthday;
  final String? gender;
  final DateTime? createdAt;

  /// What the axolotl is wearing and what's in its room.
  final AxoOutfit outfit;
  final RoomSetup room;

  /// Ids of things bought in the shop. Written only by
  /// `ProfileRepository.buy`, never by [toMap].
  final Set<String> owned;

  /// When the axolotl was last fed, bathed and played with.
  final CareState care;

  /// Set the first time the Friends page is opened.
  final String? friendCode;

  factory UserProfile.fromMap(Map<String, dynamic> data) {
    return UserProfile(
      name: (data['name'] as String?)?.trim() ?? '',
      petName: (data['petName'] as String?)?.trim().isNotEmpty == true
          ? (data['petName'] as String).trim()
          : defaultPetName,
      // The first version stored the colour as `axoColor`.
      morph: AxoMorph.fromStored((data['axoMorph'] ?? data['axoColor']) as String?),
      // Older profiles didn't keep it, so their colour then is their own.
      baseMorph: AxoMorph.fromStored((data['baseMorph'] ?? data['axoMorph'] ?? data['axoColor']) as String?),
      birthday: _date(data['birthday']),
      gender: (data['gender'] as String?)?.isNotEmpty == true ? data['gender'] as String : null,
      createdAt: _date(data['createdAt']),
      outfit: AxoOutfit.fromMap(data['outfit']),
      room: RoomSetup.fromMap(data['room']),
      owned: {...?(data['owned'] as List?)?.whereType<String>()},
      care: CareState.fromMap(data['care']),
      friendCode: data['friendCode'] as String?,
    );
  }

  /// The name, pet and personal fields. `createdAt` is set once by the
  /// repository; the outfit, room and purchases have their own writes so a
  /// rename can never undo a purchase made on another device.
  Map<String, dynamic> toMap() => {
    'name': name,
    'petName': petName,
    'axoMorph': morph.name,
    'baseMorph': baseMorph.name,
    'birthday': birthday == null ? null : Timestamp.fromDate(birthday!),
    'gender': gender,
  };

  UserProfile copyWith({String? name, String? petName, AxoMorph? morph, AxoOutfit? outfit, RoomSetup? room}) {
    return UserProfile(
      name: name ?? this.name,
      petName: petName ?? this.petName,
      morph: morph ?? this.morph,
      baseMorph: baseMorph,
      birthday: birthday,
      gender: gender,
      createdAt: createdAt,
      outfit: outfit ?? this.outfit,
      room: room ?? this.room,
      owned: owned,
      care: care,
      friendCode: friendCode,
    );
  }

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp t => t.toDate(),
    DateTime d => d,
    _ => null,
  };
}
