import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/day.dart';

/// How many finished goals a day earn drops. A day can hold as many goals
/// as you like; the ones after this earn love from your axolotl instead, so
/// ticking boxes never becomes the point.
const paidGoalsADay = 15;

/// Drops a finished goal earns, most of the time.
const dropsPerGoal = 5;

/// The most one goal can earn. Only a few big ones do.
const maxGoalDrops = 10;

/// Drops for finishing [title]: [dropsPerGoal] for most goals, more for the
/// harder ideas the app offers, and [maxGoalDrops] for the rare big steps.
int goalDrops(String title) => _harderGoals[title.trim()] ?? dropsPerGoal;

/// What finishing [title] earns when [doneBefore] goals are done already
/// today: drops for the first [paidGoalsADay], love (no drops) after.
int earnedFor(String title, int doneBefore) => doneBefore < paidGoalsADay ? goalDrops(title) : 0;

const _harderGoals = {
  // Bigger everyday jobs.
  'Cook one meal at home': 7,
  'Put one load of laundry on': 7,
  'Wash the dishes': 7,
  'One focus round': 7,
  'Take a 10-minute walk': 7,
  'Practise a language for 10 minutes': 7,
  'Phone away 30 minutes before bed': 7,
  // Big steps: the rare ones.
  "Make a call you've been putting off": maxGoalDrops,
  "Reply to a message you've been avoiding": maxGoalDrops,
  'Book an appointment you need': maxGoalDrops,
  'Do one thing from your put-off list': maxGoalDrops,
};

/// Something the person wants to do. Stored at `users/{uid}/tasks/{id}`.
///
/// A daily goal comes back every day. A one-off goal stays on the list,
/// carried over day to day, until it's done.
class Goal {
  const Goal({
    required this.id,
    required this.title,
    required this.repeatsDaily,
    required this.startDay,
    this.completedOn,
    this.archived = false,
    this.createdAt,
  });

  static const maxTitleLength = 80;

  final String id;
  final String title;
  final bool repeatsDaily;

  /// The first day the goal appears on.
  final String startDay;

  /// For one-off goals, the day it was done.
  final String? completedOn;
  final bool archived;
  final DateTime? createdAt;

  /// Reads a goal, including documents the first version of the app wrote
  /// (`task_name`, `isRepeating`, `isCompleted`, `date`).
  factory Goal.fromMap(String id, Map<String, dynamic> data, {required String today}) {
    final created = _date(data['createdAt']) ?? _date(data['date']);
    final legacyDone = data['isCompleted'] == true;
    final legacyDoneDay = _date(data['completedAt']) ?? created;
    return Goal(
      id: id,
      title: ((data['title'] ?? data['task_name']) as String?)?.trim() ?? '',
      repeatsDaily: (data['repeatsDaily'] ?? data['isRepeating'] ?? false) as bool,
      startDay: data['startDay'] as String? ?? (created != null ? dayKey(created) : today),
      completedOn:
          data['completedOn'] as String? ??
          (legacyDone ? (legacyDoneDay != null ? dayKey(legacyDoneDay) : today) : null),
      archived: data['archived'] as bool? ?? false,
      createdAt: created,
    );
  }

  /// Everything this version writes, so saving an old document also upgrades it.
  Map<String, dynamic> toMap() => {
    'title': title,
    'repeatsDaily': repeatsDaily,
    'startDay': startDay,
    'completedOn': completedOn,
    'archived': archived,
  };

  Goal copyWith({
    String? title,
    bool? repeatsDaily,
    String? completedOn,
    bool clearCompletedOn = false,
    bool? archived,
  }) {
    return Goal(
      id: id,
      title: title ?? this.title,
      repeatsDaily: repeatsDaily ?? this.repeatsDaily,
      startDay: startDay,
      completedOn: clearCompletedOn ? null : (completedOn ?? this.completedOn),
      archived: archived ?? this.archived,
      createdAt: createdAt,
    );
  }

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp t => t.toDate(),
    DateTime d => d,
    _ => null,
  };
}

/// What got done on one day. Stored at `users/{uid}/days/{yyyy-MM-dd}` as
/// `{day, done: {goalId: title}}`. Keeping the title means history still reads
/// well after a goal is deleted, and adding or removing a key is safe to repeat.
class DayRecord {
  const DayRecord({required this.day, required this.done, this.drops = const {}, this.mood, this.rest = false});

  final String day;

  /// Goal id to the goal's title at the time it was done.
  final Map<String, String> done;

  /// Goal id to the drops it earned when it was done: 0 for one that earned
  /// love instead.
  final Map<String, int> drops;

  /// What the goal [id] earned when it was done. One done before drops
  /// were kept per goal earned [dropsPerGoal].
  int dropsFor(String id) => done.containsKey(id) ? (drops[id] ?? dropsPerGoal).clamp(0, maxGoalDrops) : 0;

  /// How many of this day's finished goals earned drops: what the daily
  /// [paidGoalsADay] is counted against. It counts every goal finished that
  /// day, whether or not it's still on the list. [except] leaves one out,
  /// for a goal being finished again.
  int paid({String? except}) => done.keys.where((id) => id != except && dropsFor(id) > 0).length;

  /// The drops this day's goals earned. At most [paidGoalsADay] of them
  /// count, the biggest first, whatever the record says.
  int get earned {
    final each = [
      for (final id in done.keys)
        if (dropsFor(id) > 0) dropsFor(id),
    ]..sort((a, b) => b.compareTo(a));
    return each.take(paidGoalsADay).fold(0, (total, n) => total + n);
  }

  /// How the day felt, from the morning check-in. A `Mood` name.
  final String? mood;

  /// A day off, chosen on purpose. It keeps the streak going.
  final bool rest;

  /// Something was done, or it was a rest day.
  bool get isActive => done.isNotEmpty || rest;

  factory DayRecord.fromMap(String day, Map<String, dynamic>? data) {
    final raw = data?['done'];
    final done = <String, String>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        if (key is String && value is String) done[key] = value;
      });
    }
    final drops = <String, int>{};
    final rawDrops = data?['drops'];
    if (rawDrops is Map) {
      rawDrops.forEach((key, value) {
        if (key is String && value is num) drops[key] = value.toInt();
      });
    }
    return DayRecord(
      day: data?['day'] as String? ?? day,
      done: done,
      drops: drops,
      mood: data?['mood'] is String ? data!['mood'] as String : null,
      rest: data?['rest'] == true,
    );
  }
}
