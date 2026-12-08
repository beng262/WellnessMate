import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_stage.dart';
import '../../core/day.dart';
import '../../core/providers.dart';
import '../auth/auth_repository.dart';
import 'goal.dart';
import 'goal_logic.dart';

export '../../core/axo/axo_stage.dart';

/// Daily goals every new account starts with.
const starterGoals = [
  'Drink a glass of water',
  'Step outside for a few minutes',
  'Stretch for 5 minutes',
];

/// Ideas offered when adding a goal. Bundled with the app so nobody can edit
/// or delete them for everyone else.
const goalSuggestions = [
  'Drink a glass of water',
  'Take a short walk',
  'Read 10 pages',
  'Meditate for 5 minutes',
  'Text someone you love',
  'Eat a piece of fruit',
  'Tidy one small corner',
  'Go to bed before midnight',
  'Write one line in your diary',
  'Take your medication',
];

class GoalRepository {
  GoalRepository(this._db, this.uid);

  final FirebaseFirestore _db;
  final String uid;

  DocumentReference<Map<String, dynamic>> get _user => _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> get _goals => _user.collection('tasks');
  CollectionReference<Map<String, dynamic>> get _days => _user.collection('days');

  /// Every goal, including old ones the first version of the app wrote.
  /// The list is small, so filtering happens on the device.
  Stream<List<Goal>> watchGoals({required String today}) {
    return _goals.snapshots().map(
      (snap) => [for (final doc in snap.docs) Goal.fromMap(doc.id, doc.data(), today: today)],
    );
  }

  Stream<DayRecord> watchDay(String day) {
    return _days.doc(day).snapshots().map((doc) => DayRecord.fromMap(day, doc.data()));
  }

  /// Every day record. A year is a few hundred small documents.
  Stream<List<DayRecord>> watchAllDays() {
    return _days.snapshots().map((snap) => [for (final doc in snap.docs) DayRecord.fromMap(doc.id, doc.data())]);
  }

  /// Day records from [fromDay] to [toDay], both included.
  Stream<List<DayRecord>> watchDays({required String fromDay, required String toDay}) {
    return _days
        .where('day', isGreaterThanOrEqualTo: fromDay)
        .where('day', isLessThanOrEqualTo: toDay)
        .snapshots()
        .map((snap) => [for (final doc in snap.docs) DayRecord.fromMap(doc.id, doc.data())]);
  }

  Future<void> addGoal({required String title, required bool repeatsDaily, required String today}) {
    final doc = _goals.doc();
    final goal = Goal(id: doc.id, title: title.trim(), repeatsDaily: repeatsDaily, startDay: today);
    return doc.set({...goal.toMap(), 'createdAt': FieldValue.serverTimestamp()});
  }

  /// Marks [goal] done on [day], or not. [drops] is what it earned. Safe
  /// to repeat.
  Future<void> setDone(Goal goal, {required String day, required bool done, int drops = 0}) {
    final batch = _db.batch();
    batch.set(
      _days.doc(day),
      {
        'day': day,
        'done': {goal.id: done ? goal.title : FieldValue.delete()},
        'drops': {goal.id: done ? drops : FieldValue.delete()},
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    if (!goal.repeatsDaily) {
      final updated = done ? goal.copyWith(completedOn: day) : goal.copyWith(clearCompletedOn: true);
      batch.set(_goals.doc(goal.id), updated.toMap(), SetOptions(merge: true));
    }
    return batch.commit();
  }

  /// Saves how today feels.
  Future<void> setMood(String day, String mood) {
    return _days.doc(day).set({
      'day': day,
      'mood': mood,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Makes [day] a rest day, or an ordinary one again.
  Future<void> setRest(String day, bool rest) {
    return _days.doc(day).set({
      'day': day,
      'rest': rest,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> rename(Goal goal, String title) {
    return _goals.doc(goal.id).set(goal.copyWith(title: title.trim()).toMap(), SetOptions(merge: true));
  }

  /// A goal that has become a habit leaves the daily list, or comes back
  /// with [back]. Its history stays either way.
  Future<void> graduate(Goal goal, {bool back = false}) {
    return _goals.doc(goal.id).set(goal.copyWith(archived: !back).toMap(), SetOptions(merge: true));
  }

  /// Removes the goal from the list. Days it was done on keep their record.
  Future<void> delete(Goal goal) => _goals.doc(goal.id).delete();

  /// Puts back a goal removed with [delete], for the "Undo" action.
  Future<void> restore(Goal goal) {
    return _goals.doc(goal.id).set({
      ...goal.toMap(),
      'createdAt': goal.createdAt == null ? FieldValue.serverTimestamp() : Timestamp.fromDate(goal.createdAt!),
    });
  }
}

final goalRepositoryProvider = Provider<GoalRepository>(
  (ref) => GoalRepository(ref.watch(firestoreProvider), requireUid(ref)),
);

final goalsProvider = StreamProvider<List<Goal>>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(goalRepositoryProvider).watchGoals(today: today);
});

final dayRecordProvider = StreamProvider.family<DayRecord, String>(
  (ref, day) => ref.watch(goalRepositoryProvider).watchDay(day),
);

/// Today's list, ready for the screen.
final todayGoalsProvider = Provider<AsyncValue<List<DayGoal>>>((ref) {
  final today = ref.watch(todayProvider);
  final goals = ref.watch(goalsProvider);
  final record = ref.watch(dayRecordProvider(today));
  return switch ((goals, record)) {
    (AsyncData(value: final g), AsyncData(value: final r)) => AsyncData(goalsForDay(g, r.done.keys.toSet(), today)),
    (AsyncError(:final error, :final stackTrace), _) => AsyncError(error, stackTrace),
    (_, AsyncError(:final error, :final stackTrace)) => AsyncError(error, stackTrace),
    _ => const AsyncLoading(),
  };
});

/// Every day with a record, for the streak, the axolotl's stats and drops.
final allDaysProvider = StreamProvider<List<DayRecord>>((ref) {
  return ref.watch(goalRepositoryProvider).watchAllDays();
});

/// Day records for one month, keyed by day. The argument is any day in the month.
final monthRecordsProvider = StreamProvider.family<Map<String, DayRecord>, String>((ref, dayInMonth) {
  final date = dayFromKey(dayInMonth);
  final first = dayKey(DateTime(date.year, date.month, 1));
  final last = dayKey(DateTime(date.year, date.month + 1, 0));
  return ref
      .watch(goalRepositoryProvider)
      .watchDays(fromDay: first, toDay: last)
      .map((days) => {for (final d in days) d.day: d});
});

/// What the profile shows about you and your axolotl.
class PetStats {
  const PetStats({
    required this.streak,
    required this.goalsDone,
    required this.activeDays,
    this.weekDays = 0,
    this.dropsEarned = 0,
  });

  final int streak;

  /// Goals finished, all time.
  final int goalsDone;

  /// Drops earned by finishing goals, all time.
  final int dropsEarned;

  /// Days with at least one goal finished.
  final int activeDays;

  /// Active days among the last seven, today included.
  final int weekDays;

  /// How grown up the axolotl is drawn, from 0.1 when you first meet to 1
  /// after [AxoStage.grownAt] days of showing up. Days are never lost, so
  /// it never shrinks.
  double get growth => AxoStage.growthAt(activeDays);

  AxoStage get stage => AxoStage.of(activeDays);

  /// Days of showing up until it reaches the next stage, or null once it's
  /// grown.
  int? get daysToNextStage => switch (stage.next) {
    final next? => next.from - activeDays,
    null => null,
  };

  /// It grows with every day shown up, from a 2 cm hatchling to a grown-up
  /// 25 cm. (By days, not goals, so doing more in a day never grows it
  /// faster.)
  double get heightCm => 2 + 23 * (activeDays / AxoStage.grownAt).clamp(0.0, 1.0);

  String get friendship => switch (activeDays) {
    0 => 'Just met',
    < 3 => 'New friends',
    < 10 => 'Pals',
    < 30 => 'Good friends',
    _ => 'Best friends',
  };
}

final petStatsProvider = Provider<AsyncValue<PetStats>>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(allDaysProvider).whenData((days) {
    final active = {
      for (final d in days)
        if (d.isActive) d.day,
    };
    return PetStats(
      streak: gentleStreak(active, today),
      goalsDone: days.fold(0, (total, d) => total + d.done.length),
      dropsEarned: days.fold(0, (total, d) => total + d.earned),
      activeDays: active.length,
      weekDays: [for (var i = 0; i < 7; i++) shiftDay(today, -i)].where(active.contains).length,
    );
  });
});
