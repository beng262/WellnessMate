import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/features/care/care.dart';
import 'package:wellnessmate/features/friends/friends_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/room/furniture.dart';

void main() {
  group('care', () {
    final now = DateTime(2026, 12, 7, 12);

    test('a need is full right after care and eases down over a day', () {
      final care = CareState.fresh.caredFor(Need.snack, now);
      expect(care.level(Need.snack, now), 1);
      expect(care.level(Need.snack, now.add(const Duration(hours: 15))), closeTo(0.5, 0.01));
    });

    test('never drops below 30%, however long it has been', () {
      final care = CareState.fresh.caredFor(Need.play, now.subtract(const Duration(days: 30)));
      expect(care.level(Need.play, now), 0.3);
    });

    test('a need never looked after starts friendly, not empty', () {
      expect(CareState.fresh.level(Need.bath, now), 0.6);
      expect(CareState.fresh.wants(now), isNull);
    });

    test('the lowest need under half is the one asked for', () {
      final care = CareState.fresh
          .caredFor(Need.snack, now.subtract(const Duration(hours: 20)))
          .caredFor(Need.bath, now.subtract(const Duration(hours: 18)))
          .caredFor(Need.play, now);
      expect(care.wants(now), Need.snack);
    });

    test('care times are read from the profile', () {
      final p = UserProfile.fromMap({
        'name': 'B',
        'care': {'snackAt': now},
      });
      expect(p.care.level(Need.snack, now), 1);
    });
  });

  group('friend cards', () {
    test('share only the first name, and survive a round trip', () {
      const profile = UserProfile(
        name: 'Sam Rivers',
        petName: 'Pip',
        morph: AxoMorph.chimera,
        outfit: AxoOutfit({AxoSlot.head: Accessory.crown}),
        room: RoomSetup([Placed(Furniture.beanBag, Offset(68, 250))]),
      );
      final card = FriendCard.of(profile, streak: 4, weekDays: 5);
      expect(card.name, 'Sam');
      final back = FriendCard.fromMap(card.toMap());
      expect((back.petName, back.morph, back.streak, back.weekDays), ('Pip', AxoMorph.chimera, 4, 5));
      expect(back.outfit[AxoSlot.head], Accessory.crown);
      expect(back.room[RoomSlot.seat], Furniture.beanBag);
      expect(card.toMap().keys, isNot(contains('email')));
    });

    test('codes are tidied before lookup', () {
      expect(FriendsRepository.normalise(' ab-c 2d9 '), 'ABC2D9');
    });
  });
}
