import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/day.dart';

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
  const DayRecord({required this.day, required this.done, this.mood, this.rest = false});

  final String day;

  /// Goal id to the goal's title at the time it was done.
  final Map<String, String> done;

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
    return DayRecord(
      day: data?['day'] as String? ?? day,
      done: done,
      mood: data?['mood'] is String ? data!['mood'] as String : null,
      rest: data?['rest'] == true,
    );
  }
}
