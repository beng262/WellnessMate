import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/goals/goal_logic.dart';

Goal goal(
  String id, {
  bool daily = true,
  String start = '2026-11-01',
  String? completedOn,
  bool archived = false,
  int createdOrder = 0,
}) {
  return Goal(
    id: id,
    title: 'Goal $id',
    repeatsDaily: daily,
    startDay: start,
    completedOn: completedOn,
    archived: archived,
    createdAt: DateTime(2026, 11, 1).add(Duration(minutes: createdOrder)),
  );
}

void main() {
  const today = '2026-11-29';

  group('goalsForDay', () {
    test('daily goals show every day and use the day record for done', () {
      final result = goalsForDay([goal('a'), goal('b')], {'b'}, today);
      expect(result.map((g) => (g.goal.id, g.done)), [('a', false), ('b', true)]);
    });

    test('a goal does not show before its start day', () {
      expect(goalsForDay([goal('a', start: '2026-11-30')], {}, today), isEmpty);
    });

    test('an unfinished one-off goal carries over to today', () {
      final result = goalsForDay([goal('a', daily: false, start: '2026-11-20')], {}, today);
      expect(result.single.done, isFalse);
    });

    test('a one-off goal done today shows as done; done earlier is hidden', () {
      final result = goalsForDay(
        [goal('a', daily: false, completedOn: today), goal('b', daily: false, completedOn: '2026-11-28')],
        {},
        today,
      );
      expect(result.map((g) => (g.goal.id, g.done)), [('a', true)]);
    });

    test('archived and untitled goals are left out', () {
      final untitled = Goal(id: 'x', title: '', repeatsDaily: true, startDay: '2026-11-01');
      expect(goalsForDay([goal('a', archived: true), untitled], {}, today), isEmpty);
    });

    test('unfinished first, then in the order they were added', () {
      final result = goalsForDay(
        [goal('c', createdOrder: 3), goal('a', createdOrder: 1), goal('b', createdOrder: 2)],
        {'a'},
        today,
      );
      expect(result.map((g) => g.goal.id), ['b', 'c', 'a']);
    });
  });

  group('gentleStreak', () {
    test('counts days in a row, today included once it is active', () {
      expect(gentleStreak({'2026-11-27', '2026-11-28', today}, today), 3);
    });

    test('today not done yet does not break it', () {
      expect(gentleStreak({'2026-11-27', '2026-11-28'}, today), 2);
    });

    test('one missed day is forgiven: the streak regrows around it', () {
      expect(gentleStreak({'2026-11-25', '2026-11-26', '2026-11-28', today}, today), 4);
    });

    test('two missed days in a row start it again', () {
      expect(gentleStreak({'2026-11-24', '2026-11-25', '2026-11-28', today}, today), 2);
    });

    test('nothing yet is zero', () {
      expect(gentleStreak({}, today), 0);
    });
  });

  group('DayRecord', () {
    test('a rest day counts as active, and the mood is read back', () {
      final r = DayRecord.fromMap(today, {'day': today, 'rest': true, 'mood': 'sad'});
      expect(r.isActive, isTrue);
      expect(r.mood, 'sad');
      expect(DayRecord.fromMap(today, null).isActive, isFalse);
    });
  });

  group('currentStreak', () {
    test('counts back from today when today is active', () {
      expect(currentStreak({'2026-11-27', '2026-11-28', today}, today), 3);
    });

    test('an unfinished today does not break the streak', () {
      expect(currentStreak({'2026-11-27', '2026-11-28'}, today), 2);
    });

    test('a missed day ends it', () {
      expect(currentStreak({'2026-11-25', '2026-11-26', today}, today), 1);
    });

    test('nothing done is zero', () {
      expect(currentStreak({}, today), 0);
    });

    test('runs across a month end', () {
      expect(currentStreak({'2026-10-31', '2026-11-01'}, '2026-11-01'), 2);
    });
  });
}
