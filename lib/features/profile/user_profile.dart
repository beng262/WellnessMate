import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/widgets/axo_avatar.dart';

/// Stored at `users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.name,
    required this.petName,
    required this.morph,
    this.birthday,
    this.gender,
    this.createdAt,
  });

  static const defaultPetName = 'Axo';
  static const maxNameLength = 40;
  static const maxPetNameLength = 24;

  final String name;
  final String petName;
  final AxoMorph morph;
  final DateTime? birthday;
  final String? gender;
  final DateTime? createdAt;

  factory UserProfile.fromMap(Map<String, dynamic> data) {
    return UserProfile(
      name: (data['name'] as String?)?.trim() ?? '',
      petName: (data['petName'] as String?)?.trim().isNotEmpty == true
          ? (data['petName'] as String).trim()
          : defaultPetName,
      // The first version stored the colour as `axoColor`.
      morph: AxoMorph.fromStored((data['axoMorph'] ?? data['axoColor']) as String?),
      birthday: _date(data['birthday']),
      gender: (data['gender'] as String?)?.isNotEmpty == true ? data['gender'] as String : null,
      createdAt: _date(data['createdAt']),
    );
  }

  /// Fields this version writes. `createdAt` is set once by the repository.
  Map<String, dynamic> toMap() => {
    'name': name,
    'petName': petName,
    'axoMorph': morph.name,
    'birthday': birthday == null ? null : Timestamp.fromDate(birthday!),
    'gender': gender,
  };

  UserProfile copyWith({String? name, String? petName, AxoMorph? morph}) {
    return UserProfile(
      name: name ?? this.name,
      petName: petName ?? this.petName,
      morph: morph ?? this.morph,
      birthday: birthday,
      gender: gender,
      createdAt: createdAt,
    );
  }

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp t => t.toDate(),
    DateTime d => d,
    _ => null,
  };
}
