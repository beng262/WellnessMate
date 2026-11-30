import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/widgets/axo_avatar.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/journal/journal_entry.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';

void main() {
  const today = '2026-11-29';

  group('Goal.fromMap', () {
    test('reads documents written by this version', () {
      final g = Goal.fromMap('g1', {
        'title': 'Walk',
        'repeatsDaily': true,
        'startDay': '2026-11-01',
        'completedOn': null,
        'archived': false,
      }, today: today);
      expect((g.title, g.repeatsDaily, g.startDay, g.completedOn), ('Walk', true, '2026-11-01', null));
    });

    test('reads documents written by the first version of the app', () {
      final created = Timestamp.fromDate(DateTime(2026, 10, 3, 9));
      final open = Goal.fromMap('g1', {'task_name': 'Go outside', 'isCompleted': false, 'date': created}, today: today);
      expect(
        (open.title, open.repeatsDaily, open.startDay, open.completedOn),
        ('Go outside', false, '2026-10-03', null),
      );

      final done = Goal.fromMap('g2', {
        'task_name': 'Start a book',
        'isCompleted': true,
        'isRepeating': true,
        'date': created,
        'completedAt': Timestamp.fromDate(DateTime(2026, 10, 5, 20)),
      }, today: today);
      expect((done.repeatsDaily, done.completedOn), (true, '2026-10-05'));
    });

    test('toMap writes the new field names so old documents get upgraded', () {
      final g = Goal.fromMap('g1', {'task_name': 'Go outside', 'isCompleted': false}, today: today);
      expect(g.toMap(), {
        'title': 'Go outside',
        'repeatsDaily': false,
        'startDay': today,
        'completedOn': null,
        'archived': false,
      });
    });
  });

  test('DayRecord ignores anything that is not id to title', () {
    final r = DayRecord.fromMap('2026-11-29', {
      'day': '2026-11-29',
      'done': {'a': 'Walk', 'b': 3},
    });
    expect(r.done, {'a': 'Walk'});
    expect(DayRecord.fromMap('2026-11-29', null).isActive, isFalse);
  });

  group('UserProfile.fromMap', () {
    test('maps the old axoColor values onto morphs', () {
      expect(UserProfile.fromMap({'name': 'B', 'axoColor': 'pink'}).morph, AxoMorph.blossom);
      expect(UserProfile.fromMap({'name': 'B', 'axoColor': 'purple'}).morph, AxoMorph.lilac);
      expect(UserProfile.fromMap({'name': 'B', 'axoColor': 'blue'}).morph, AxoMorph.mist);
    });

    test('fills in a pet name for older profiles', () {
      expect(UserProfile.fromMap({'name': 'B'}).petName, UserProfile.defaultPetName);
    });

    test('a stored morph wins over the old colour', () {
      expect(UserProfile.fromMap({'axoMorph': 'sunny', 'axoColor': 'pink'}).morph, AxoMorph.sunny);
    });
  });

  group('Mood', () {
    test('reads the image paths the first version stored', () {
      expect(Mood.fromStored('images/emojis/crying.png'), Mood.crying);
      expect(Mood.fromStored('loving'), Mood.loving);
      expect(Mood.fromStored('something else'), Mood.neutral);
    });

    test('every mood has a bundled face', () {
      for (final mood in Mood.values) {
        expect(mood.asset, startsWith('images/emojis/'));
      }
    });
  });

  test('every morph fills in all colour placeholders', () {
    for (final morph in AxoMorph.values) {
      expect(morph.svg, isNot(contains('{')), reason: morph.name);
    }
    expect(AxoMorph.fromStored('nonsense'), AxoMorph.mist);
  });
}
