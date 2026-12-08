import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/goals/goal_repository.dart';
import 'package:wellnessmate/features/journal/journal_entry.dart';
import 'package:wellnessmate/features/journal/journal_repository.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';

void main() {
  const uid = 'user-1';
  const today = '2026-11-29';
  late FakeFirebaseFirestore db;
  late GoalRepository goals;

  setUp(() {
    db = FakeFirebaseFirestore();
    goals = GoalRepository(db, uid);
  });

  Future<Goal> onlyGoal() async => (await goals.watchGoals(today: today).first).single;

  test('data is stored under the signed-in user', () async {
    await goals.addGoal(title: '  Walk  ', repeatsDaily: true, today: today);
    final docs = await db.collection('users').doc(uid).collection('tasks').get();
    expect(docs.docs.single.data()['title'], 'Walk');
    expect((await db.collection('users').doc('someone-else').collection('tasks').get()).docs, isEmpty);
  });

  test('a goal unticked and ticked again is paid once, for what it earned the last time', () async {
    await goals.addGoal(title: 'Walk', repeatsDaily: true, today: today);
    final g = await onlyGoal();
    await goals.setDone(g, day: today, done: true, drops: 7);
    expect((await goals.watchDay(today).first).earned, 7);
    await goals.setDone(g, day: today, done: false);
    expect((await goals.watchDay(today).first).earned, 0);
    await goals.setDone(g, day: today, done: true, drops: 5);
    final day = await goals.watchDay(today).first;
    expect(day.paid(), 1);
    expect(day.earned, 5);
  });

  test('marking a daily goal done records it on the day, and can be undone', () async {
    await goals.addGoal(title: 'Walk', repeatsDaily: true, today: today);
    final g = await onlyGoal();

    await goals.setDone(g, day: today, done: true);
    await goals.setDone(g, day: today, done: true); // a double tap changes nothing
    expect((await goals.watchDay(today).first).done, {g.id: 'Walk'});

    await goals.setDone(g, day: today, done: false);
    expect((await goals.watchDay(today).first).isActive, isFalse);
  });

  test('a one-off goal remembers the day it was finished', () async {
    await goals.addGoal(title: 'Call the dentist', repeatsDaily: false, today: today);
    await goals.setDone(await onlyGoal(), day: today, done: true);
    expect((await onlyGoal()).completedOn, today);

    await goals.setDone(await onlyGoal(), day: today, done: false);
    expect((await onlyGoal()).completedOn, isNull);
  });

  test('ticking an old-format goal upgrades the document', () async {
    await db.collection('users').doc(uid).collection('tasks').doc('old').set({
      'task_name': 'Go outside',
      'isCompleted': false,
    });
    await goals.setDone(await onlyGoal(), day: today, done: true);
    final data = (await db.collection('users').doc(uid).collection('tasks').doc('old').get()).data()!;
    expect(data['title'], 'Go outside');
    expect(data['completedOn'], today);
  });

  test('deleting a goal keeps the history, and restore brings it back', () async {
    await goals.addGoal(title: 'Walk', repeatsDaily: true, today: today);
    final g = await onlyGoal();
    await goals.setDone(g, day: today, done: true);
    await goals.delete(g);
    expect(await goals.watchGoals(today: today).first, isEmpty);
    expect((await goals.watchDay(today).first).done, {g.id: 'Walk'});

    await goals.restore(g);
    expect((await onlyGoal()).title, 'Walk');
  });

  test('watchDays returns only the requested range', () async {
    await goals.addGoal(title: 'Walk', repeatsDaily: true, today: '2026-10-01');
    final g = await onlyGoal();
    for (final day in ['2026-10-31', '2026-11-01', '2026-11-30', '2026-12-01']) {
      await goals.setDone(g, day: day, done: true);
    }
    final days = await goals.watchDays(fromDay: '2026-11-01', toDay: '2026-11-30').first;
    expect(days.map((d) => d.day).toSet(), {'2026-11-01', '2026-11-30'});
  });

  group('ProfileRepository', () {
    late ProfileRepository profiles;
    setUp(() => profiles = ProfileRepository(db));

    const profile = UserProfile(name: 'Bengi', petName: 'Pip', morph: AxoMorph.sunny);

    test('create saves the profile and the starter goals together', () async {
      await profiles.create(uid, profile, today: today);
      final saved = await profiles.watch(uid).first;
      expect((saved!.name, saved.petName, saved.morph), ('Bengi', 'Pip', AxoMorph.sunny));
      final starter = await goals.watchGoals(today: today).first;
      expect(starter.map((g) => g.title).toSet(), starterGoals.toSet());
      expect(starter.every((g) => g.repeatsDaily && g.startDay == today), isTrue);
    });

    test('deleteAllData removes every document for the user and nobody else', () async {
      await profiles.create(uid, profile, today: today);
      await goals.setDone((await goals.watchGoals(today: today).first).first, day: today, done: true);
      await JournalRepository(db, uid).add(text: 'Hello', mood: Mood.happy, date: DateTime(2026, 11, 29));
      await profiles.create('someone-else', profile, today: today);

      await profiles.deleteAllData(uid);

      final user = db.collection('users').doc(uid);
      expect((await user.get()).exists, isFalse);
      for (final name in userCollections) {
        expect((await user.collection(name).get()).docs, isEmpty, reason: name);
      }
      expect((await db.collection('users').doc('someone-else').get()).exists, isTrue);
    });
  });

  test('journal entries come back newest first', () async {
    final journal = JournalRepository(db, uid);
    await journal.add(text: 'Older', mood: Mood.sad, date: DateTime(2026, 11, 27));
    await journal.add(text: 'Newer', mood: Mood.loving, date: DateTime(2026, 11, 28));
    final entries = await journal.watchEntries().first;
    expect(entries.map((e) => (e.text, e.mood)), [('Newer', Mood.loving), ('Older', Mood.sad)]);
  });
}
