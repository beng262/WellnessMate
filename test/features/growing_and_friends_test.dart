import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/features/friends/friends_repository.dart';
import 'package:wellnessmate/features/goals/goal_repository.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/room/room_view.dart';
import 'package:wellnessmate/features/shop/drops.dart';

void main() {
  test('the bubble bed floats up in the water, and the axolotl sleeps in it', () {
    const bed = Furniture.bubbleBed;
    expect(bed.isBed && bed.isRestSpot && bed.floats, isTrue);
    expect(Furniture.clamBed.floats, isFalse);
    // Dragged down to the floor, it stays up in the water.
    expect(bed.fit(const Offset(200, 300)).dy, lessThan(220));
    expect(bed.fit(bed.home).dy, bed.home.dy);
  });

  test('swimming over to rest, the axolotl heads for where it will lie or sit', () {
    final (bedSpot, bedHeight, bedTurn) = restLanding(Placed(Furniture.bubbleBed, Furniture.bubbleBed.home));
    expect(bedSpot.dy, lessThan(260), reason: 'up in the water, not on the floor');
    expect(bedTurn, isNot(0));
    expect(bedHeight, lessThan(88));
    final (chairSpot, chairHeight, chairTurn) = restLanding(Placed(Furniture.eggChair, Furniture.eggChair.home));
    expect(chairHeight, 70);
    expect(chairTurn, 0);
    expect((chairSpot.dx - Furniture.eggChair.home.dx).abs(), lessThan(10));
  });

  test('on the emulators, drop packs are free test purchases that add their drops', () async {
    final db = FakeFirebaseFirestore();
    final repo = DropsRepository(db);
    final store = TestDrops()..listen('me', repo);
    expect(store.isTest, isTrue);
    final packs = await store.packs();
    expect(packs.map((p) => p.drops), [1000, 3000, 8000]);
    expect(await store.buy(packs.first), isTrue);
    final grants = await db.collection('users').doc('me').collection('drops').get();
    expect(grants.docs.single.data()['amount'], 1000);
  });

  test('the axolotl grows up through seven levels with days shown up, and visits as a teen', () {
    expect(AxoStage.values.length, 7);
    expect(
      [
        for (final days in [0, 1, 2, 4, 5, 8, 9, 13, 14, 24, 25, 39, 40, 400]) AxoStage.of(days),
      ],
      [
        AxoStage.hatchling,
        AxoStage.hatchling,
        AxoStage.baby,
        AxoStage.baby,
        AxoStage.little,
        AxoStage.little,
        AxoStage.youngster,
        AxoStage.youngster,
        AxoStage.teen,
        AxoStage.teen,
        AxoStage.young,
        AxoStage.young,
        AxoStage.grown,
        AxoStage.grown,
      ],
    );
    expect(AxoStage.hatchling.level, 1);
    expect(AxoStage.grown.level, 7);
    expect(AxoStage.grown.next, isNull);
    expect(AxoStage.of(13).canVisit, isFalse);
    expect(AxoStage.of(14).canVisit, isTrue);
    // Each level starts later and is drawn bigger than the one before.
    for (final stage in AxoStage.values.skip(1)) {
      final before = AxoStage.values[stage.index - 1];
      expect(stage.from, greaterThan(before.from));
      expect(stage.growth, greaterThan(before.growth));
      expect(AxoStage.ofGrowth(stage.growth), stage, reason: 'a friend sees the same level');
    }
    expect(AxoStage.grown.from, AxoStage.grownAt);
  });

  test('how grown it is, how tall, and how long to the next level all go by days shown up', () {
    const first = PetStats(streak: 0, goalsDone: 0, activeDays: 0);
    expect(first.growth, closeTo(0.1, 1e-9));
    expect(first.stage, AxoStage.hatchling);
    expect(first.daysToNextStage, 2);
    expect(first.heightCm, 2);
    // Doing lots in a day doesn't grow it any faster.
    const busy = PetStats(streak: 3, goalsDone: 300, activeDays: 3);
    const steady = PetStats(streak: 3, goalsDone: 3, activeDays: 3);
    expect(busy.growth, steady.growth);
    expect(busy.heightCm, steady.heightCm);
    expect(steady.stage, AxoStage.baby);
    expect(steady.daysToNextStage, 2);
    const teen = PetStats(streak: 0, goalsDone: 20, activeDays: 20);
    expect(teen.stage, AxoStage.teen);
    expect(teen.daysToNextStage, 5);
    expect(teen.growth, greaterThan(steady.growth));
    const grown = PetStats(streak: 0, goalsDone: 0, activeDays: 90);
    expect(grown.growth, 1);
    expect(grown.heightCm, 25);
    expect(grown.daysToNextStage, isNull);
  });

  test('blocking someone unfriends both ways, drops their request and their unread notes', () async {
    final db = FakeFirebaseFirestore();
    final repo = FriendsRepository(db);
    const card = FriendCard(name: 'Sam', petName: 'Dot', morph: AxoMorph.mist);
    await repo.sendRequest(from: 'sam', card: card, to: 'me');
    await repo.accept('me', 'sam');
    await repo.sendRequest(from: 'sam', card: card, to: 'me');
    await repo.cheer(from: 'sam', fromName: 'Sam', to: 'me', kind: Cheer.missedYou, note: 'hey');
    await repo.cheer(from: 'ada', fromName: 'Ada', to: 'me', kind: Cheer.missedYou, note: 'hello');

    await repo.block('me', 'sam', name: 'S' * 60);
    expect(await repo.watchBlocked('me').first, {'sam': 'S' * 40});
    for (final (owner, friend) in [('me', 'sam'), ('sam', 'me')]) {
      final doc = await db.collection('users').doc(owner).collection('friends').doc(friend).get();
      expect(doc.exists, isFalse);
    }
    expect(await repo.watchRequests('me').first, isEmpty);
    final notes = await repo.watchCheers('me').first;
    expect(notes.map((c) => c.fromUid), ['ada'], reason: "only the blocked person's notes go");

    await repo.unblock('me', 'sam');
    expect(await repo.watchBlocked('me').first, isEmpty);
  });

  test('a report says who, why and what was said, and keeps the note short', () async {
    final db = FakeFirebaseFirestore();
    final repo = FriendsRepository(db);
    await repo.report(from: 'me', about: 'sam', reason: ReportReason.unkind, note: '  ${'x' * 400}  ');
    await repo.report(from: 'me', about: 'sam', reason: ReportReason.spam);
    final reports = (await db.collection('reports').get()).docs.map((d) => d.data()).toList();
    final unkind = reports.firstWhere((r) => r['reason'] == 'unkind');
    expect(unkind['from'], 'me');
    expect(unkind['about'], 'sam');
    expect((unkind['text'] as String).length, 300);
    expect(reports.firstWhere((r) => r['reason'] == 'spam').containsKey('text'), isFalse);
  });

  test("a card with the wrong kind of values in it still reads, as a stranger's might", () {
    final card = FriendCard.fromMap(const {'name': 7, 'petName': null, 'growth': 'big', 'streak': 'lots'});
    expect(card.growth, 1);
    expect(card.streak, 0);
  });

  test('beds and chairs are both places to rest; only beds are tucked into', () {
    expect(Furniture.clamBed.slot, RoomSlot.seat);
    expect(Furniture.clamBed.isRestSpot && Furniture.clamBed.isBed, isTrue);
    expect(Furniture.eggChair.isRestSpot, isTrue);
    expect(Furniture.eggChair.isBed, isFalse);
    expect(Furniture.rock.isRestSpot, isFalse);
  });

  test('prompts and notes: a note is kept to 140 characters, and a visit is sent by visiting', () async {
    final db = FakeFirebaseFirestore();
    final repo = FriendsRepository(db);
    expect(Cheer.prompts, isNot(contains(Cheer.visit)));
    expect(
      Cheer.prompts.map((c) => c.message),
      containsAll(['Hi!', "So glad you're here.", 'Missed you!', 'Love you.', 'Wish you were here.']),
    );
    await repo.cheer(from: 'a', fromName: 'Sam', to: 'b', kind: Cheer.missedYou, note: '  ${'x' * 200}  ');
    await repo.cheer(from: 'a', fromName: 'Sam', to: 'b', kind: Cheer.visit);
    final got = await repo.watchCheers('b').first;
    final note = got.firstWhere((c) => c.kind == Cheer.missedYou);
    expect(note.note!.length, Cheer.maxNote);
    expect(note.fromUid, 'a');
    expect(got.firstWhere((c) => c.kind == Cheer.visit).note, isNull);
  });

  test("a friend's card carries how grown their axolotl is", () {
    const card = FriendCard(name: 'Mina', petName: 'Bubbles', morph: AxoMorph.moss, growth: 0.4);
    expect(FriendCard.fromMap(card.toMap()).growth, 0.4);
    expect(FriendCard.fromMap(const {'name': 'Old'}).growth, 1);
  });
}
