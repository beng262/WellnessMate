import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day.dart';
import '../../core/providers.dart';
import 'goal.dart';
import 'goal_repository.dart';

// The aim is for goals to become habits that last without the app. So:
// gifts reward days you showed up, all time, and a missed day never takes
// one away; and a daily goal done most days for four weeks can graduate,
// leaving the list with a thank-you, because you don't need reminding any
// more.

/// The days looked at to judge whether a goal has become a habit.
const habitWindow = 28;

/// Days done, out of the last [habitWindow], for a goal to graduate.
const graduateAfter = 21;

/// How many of the last [habitWindow] days, today included, [goalId] was
/// done on.
int daysDoneRecently(String goalId, Iterable<DayRecord> days, String today) {
  final from = shiftDay(today, -(habitWindow - 1));
  return days
      .where((d) => d.day.compareTo(from) >= 0 && d.day.compareTo(today) <= 0 && d.done.containsKey(goalId))
      .length;
}

/// Daily goals done on [graduateAfter] or more of the last [habitWindow] days.
List<Goal> readyToGraduate(Iterable<Goal> goals, Iterable<DayRecord> days, String today) => [
  for (final g in goals)
    if (g.repeatsDaily && !g.archived && g.title.isNotEmpty && daysDoneRecently(g.id, days, today) >= graduateAfter) g,
];

final readyToGraduateProvider = Provider<List<Goal>>((ref) {
  final goals = ref.watch(goalsProvider).value;
  final days = ref.watch(allDaysProvider).value;
  if (goals == null || days == null) return const [];
  return readyToGraduate(goals, days, ref.watch(todayProvider));
});

/// Goals that graduated: habits now, off the daily list.
final graduatedProvider = Provider<List<Goal>>((ref) {
  return [...?ref.watch(goalsProvider).value?.where((g) => g.archived && g.title.isNotEmpty)];
});

/// A number remembered on the device, such as the last gift celebrated.
class _SavedInt extends Notifier<int> {
  _SavedInt(this._key, [this._unset = 0]);

  final String _key;
  final int _unset;

  @override
  int build() => ref.watch(sharedPreferencesProvider).getInt(_key) ?? _unset;

  void set(int value) {
    state = value;
    ref.read(sharedPreferencesProvider).setInt(_key, value);
  }
}

/// The most days-shown-up gift already celebrated.
final giftsSeenProvider = NotifierProvider<_SavedInt, int>(() => _SavedInt('gifts_seen'));

/// The level ([AxoStage.level]) the axolotl had reached when growing up was
/// last celebrated. 1, a hatchling, needs no celebrating.
final stageSeenProvider = NotifierProvider<_SavedInt, int>(() => _SavedInt('stage_seen', 1));

/// Goals already offered graduation, so each is offered once (the goal's
/// menu still has it).
final graduationOfferedProvider = NotifierProvider<_OfferedGoals, Set<String>>(_OfferedGoals.new);

class _OfferedGoals extends Notifier<Set<String>> {
  static const _key = 'graduation_offered';

  @override
  Set<String> build() => (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const []).toSet();

  void add(String goalId) {
    state = {...state, goalId};
    ref.read(sharedPreferencesProvider).setStringList(_key, state.toList());
  }
}

/// A ready-made set of goals for one area of life, small enough to start
/// on a bad day.
class GoalMode {
  const GoalMode(this.name, this.blurb, this.icon, this.color, this.goals);

  final String name;
  final String blurb;
  final IconData icon;
  final Color color;
  final List<String> goals;
}

const goalModes = [
  GoalMode('Eating well', 'Gentle food habits. No calories, no rules.', Icons.restaurant_rounded, Color(0xFFFF8A5B), [
    'Drink a glass of water with each meal',
    'Eat a piece of fruit',
    'Add a vegetable to one meal',
    'Eat breakfast',
    'Cook one meal at home',
    'Eat one meal away from screens',
    'Pack a snack for later',
  ]),
  GoalMode('Learning a language', 'A little every day beats a lot once.', Icons.translate_rounded, Color(0xFF5B8DEF), [
    'Practise a language for 10 minutes',
    'Learn 5 new words',
    'Review yesterday\'s words',
    'Listen to a song or podcast in it',
    'Say 3 sentences out loud',
    'Label 3 things at home in it',
  ]),
  GoalMode('Moving', 'Any movement counts.', Icons.directions_walk_rounded, Color(0xFF8B7CF6), [
    'Take a 10-minute walk',
    'Stretch for 5 minutes',
    'Dance to one song',
    'Take the stairs once',
  ]),
  GoalMode('Sleep', 'Wind down the same way each night.', Icons.bedtime_rounded, Color(0xFF6C6FE0), [
    'Go to bed before midnight',
    'Phone away 30 minutes before bed',
    'Get up at the same time',
    'Open the curtains when you wake up',
  ]),
  GoalMode('Calm', 'Small pauses for a busy head.', Icons.spa_rounded, Color(0xFF2FBF98), [
    'Breathe slowly for one minute',
    'Write 3 good things about today',
    'Step outside for fresh air',
    'Listen to a song you love',
  ]),
  GoalMode('Study and focus', 'One thing at a time.', Icons.menu_book_rounded, Color(0xFF26B5C7), [
    'One focus round',
    'Clear your desk',
    'Write tomorrow\'s top 3',
    'Read 10 pages',
  ]),
  GoalMode('Home', 'Tiny tidies, not big cleans.', Icons.cleaning_services_rounded, Color(0xFFF5A524), [
    'Tidy one small corner',
    'Wash the dishes',
    'Put one load of laundry on',
    'Take the rubbish out',
  ]),
  GoalMode(
    'Big steps',
    'The hard ones, for when you have it in you. 10 drops each.',
    Icons.landscape_rounded,
    Color(0xFFE0569B),
    [
      "Make a call you've been putting off",
      "Reply to a message you've been avoiding",
      'Book an appointment you need',
      'Do one thing from your put-off list',
    ],
  ),
];
