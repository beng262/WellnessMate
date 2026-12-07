import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/day.dart';
import 'package:wellnessmate/core/theme/comfort_settings.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/goals/goal_look.dart';
import 'package:wellnessmate/features/goals/habits.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/shop/catalog.dart';

void main() {
  const today = '2026-12-07';
  List<DayRecord> doneOn(String goalId, int days, {int from = 0}) => [
    for (var i = from; i < from + days; i++) DayRecord(day: shiftDay(today, -i), done: {goalId: 'Water'}),
  ];

  group('graduating habits', () {
    const water = Goal(id: 'w', title: 'Water', repeatsDaily: true, startDay: '2026-01-01');

    test('counts only the last four weeks', () {
      expect(daysDoneRecently('w', doneOn('w', 30), today), habitWindow);
      expect(daysDoneRecently('w', doneOn('w', 10, from: 28), today), 0);
    });

    test('a daily goal done on 21 of 28 days is ready; 20 is not', () {
      expect(readyToGraduate([water], doneOn('w', graduateAfter), today), [water]);
      expect(readyToGraduate([water], doneOn('w', graduateAfter - 1), today), isEmpty);
    });

    test('one-off and graduated goals are never offered', () {
      final days = doneOn('w', 28);
      expect(readyToGraduate([water.copyWith(repeatsDaily: false)], days, today), isEmpty);
      expect(readyToGraduate([water.copyWith(archived: true)], days, today), isEmpty);
    });
  });

  group('gifts for showing up', () {
    test('come in order and are never taken away', () {
      expect(giftsEarned(0), isEmpty);
      expect(giftsEarned(3).map((i) => i.id), ['room:puffPillow']);
      expect(giftsEarned(1000).length, showUpGifts.length);
      expect(nextGift(3)?.$2, 7);
      expect(nextGift(1000), isNull);
    });

    test('every gift is a real shop item', () {
      for (final id in showUpGifts.keys) {
        expect(shopItem(id), isNotNull, reason: id);
      }
    });

    test('an earned gift is owned, and one bought early is paid back', () {
      const profile = UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist);
      final star = shopItem('room:starPillow')!;
      expect(owns(profile, star, shownUp: 6), isFalse);
      expect(owns(profile, star, shownUp: 7), isTrue);
      final early = dropsBalance(goalsDone: 10, owned: const ['room:starPillow'], shownUp: 6);
      final later = dropsBalance(goalsDone: 10, owned: const ['room:starPillow'], shownUp: 7);
      expect(later - early, star.price);
    });
  });

  test('goal modes are small and every idea has its own icon or the star', () {
    for (final mode in goalModes) {
      expect(mode.goals.length, inInclusiveRange(4, 7), reason: mode.name);
    }
    expect(goalLook('Learn 5 new words').icon, goalModes[1].icon);
  });

  group('room', () {
    test('cushions, patterned floors and the rest survive a save and load', () {
      final room = RoomSetup.starter.placing(Furniture.heartPillow).styled(RoomStyle.galaxyFloor);
      final back = RoomSetup.fromMap(room.toMap());
      expect(back, room);
      expect(back[RoomSlot.cushion], Furniture.heartPillow);
      expect(back.style(RoomPart.ground).floorPattern, FloorPattern.galaxy);
      // The rules allow at most eight keys in the room map.
      expect(room.toMap().length, lessThanOrEqualTo(8));
    });

    test('the starter room has no cushion and plain floors', () {
      expect(RoomSetup.starter[RoomSlot.cushion], isNull);
      expect(RoomSetup.starter.style(RoomPart.ground).floorPattern, FloorPattern.plain);
    });
  });

  test('comfort settings start with everything off but buzzes', () {
    const c = ComfortSettings();
    expect([c.calmMotion, c.hideStreaks, c.oneAtATime, c.quietAxo], everyElement(isFalse));
    expect(c.buzzes, isTrue);
  });
}
