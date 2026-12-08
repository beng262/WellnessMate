import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/shop/catalog.dart';
import 'package:wellnessmate/features/shop/drops.dart';

void main() {
  test('most goals earn 5, harder ideas more, the rare big steps 10, and only the first 15 a day', () {
    expect(goalDrops('Walk the dog'), dropsPerGoal);
    expect(goalDrops('Cook one meal at home'), 7);
    expect(goalDrops("Make a call you've been putting off"), maxGoalDrops);
    expect(earnedFor('Cook one meal at home', 14), 7);
    expect(earnedFor('Cook one meal at home', 15), 0);
  });

  test("a day's drops: what each goal earned, or 5 each for goals done before that was kept", () {
    final now = DayRecord(day: '2026-12-08', done: {'a': 'A', 'b': 'B', 'c': 'C'}, drops: {'a': 5, 'b': 10, 'c': 0});
    expect(now.earned, 15);
    final before = DayRecord(day: '2026-12-01', done: {for (var i = 0; i < 20; i++) 'g$i': 'Goal $i'});
    expect(before.earned, paidGoalsADay * dropsPerGoal);
  });

  test('the daily 15 counts every goal finished that day, even ones since taken off the list', () {
    final full = DayRecord(
      day: '2026-12-08',
      done: {for (var i = 0; i < paidGoalsADay; i++) 'g$i': 'Goal $i'},
      drops: {for (var i = 0; i < paidGoalsADay; i++) 'g$i': dropsPerGoal},
    );
    expect(full.paid(), paidGoalsADay);
    expect(earnedFor('Walk the dog', full.paid()), 0, reason: 'a new goal after 15 earns love');
    // One of the 15 unticked and ticked again doesn't count against itself.
    expect(full.paid(except: 'g3'), paidGoalsADay - 1);
    expect(earnedFor('Walk the dog', full.paid(except: 'g3')), dropsPerGoal);
    // Goals that earned love don't use the 15 up; ones from before drops
    // were kept per goal do.
    final some = DayRecord(day: '2026-12-08', done: {'a': 'A', 'b': 'B', 'c': 'C'}, drops: {'a': 5, 'b': 0});
    expect(some.paid(), 2);
    expect(some.dropsFor('b'), 0);
    expect(some.dropsFor('c'), dropsPerGoal);
    expect(some.dropsFor('never done'), 0);
  });

  test("a day never pays more than 15 goals, or more than 10 for one, whatever its record says", () {
    final stuffed = DayRecord(
      day: '2026-12-08',
      done: {for (var i = 0; i < 40; i++) 'g$i': 'Goal $i'},
      drops: {for (var i = 0; i < 40; i++) 'g$i': 999},
    );
    expect(stuffed.earned, paidGoalsADay * maxGoalDrops);
    final owing = DayRecord(day: '2026-12-08', done: {'a': 'A'}, drops: {'a': -50});
    expect(owing.earned, 0);
    // Drops for a goal that isn't done don't count.
    final undone = DayRecord(day: '2026-12-08', done: {'a': 'A'}, drops: {'a': 5, 'gone': 10});
    expect(undone.earned, 5);
    // Past the 15, the biggest are the ones that count.
    final mixed = DayRecord(
      day: '2026-12-08',
      done: {for (var i = 0; i < 16; i++) 'g$i': 'Goal $i'},
      drops: {for (var i = 0; i < 16; i++) 'g$i': i == 0 ? 10 : 5},
    );
    expect(mixed.earned, 10 + 14 * 5);
  });

  test('a purchase is filed under its order number, or the start of its token, so it only counts once', () {
    PurchaseDetails bought({String? order, String token = ''}) => PurchaseDetails(
      purchaseID: order,
      productID: 'drops_small',
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: token,
        source: 'google_play',
      ),
      transactionDate: '1765180800000',
      status: PurchaseStatus.purchased,
    );
    expect(purchaseKey(bought(order: 'GPA.1234-5678', token: 'tok')), 'GPA.1234-5678');
    expect(purchaseKey(bought(order: '', token: 't' * 180)), 't' * 100);
    expect(purchaseKey(bought(token: 'short-token')), 'short-token');
    expect(purchaseKey(bought()), 'drops_small-1765180800000');
    // The same purchase, delivered twice, gets the same key both times.
    expect(purchaseKey(bought(token: 'abc')), purchaseKey(bought(token: 'abc')));
  });

  test('everything in the shop, with every copy of every piece, fits what a profile may hold', () {
    final all = [...shopItems, ...paintItems, ...colourKits];
    final pieces = all.where((i) => i.furniture != null).length;
    // The security rules stop a profile's `owned` list at 400.
    expect(all.length + pieces * (RoomSetup.maxCopies - 1), lessThanOrEqualTo(400));
  });

  test('every colour, accessory and piece of furniture is in the shop once', () {
    final ids = [...shopItems, ...paintItems, ...colourKits].map((i) => i.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(shopItems.where((i) => i.morph != null).map((i) => i.morph), AxoMorph.values);
    expect(AxoMorph.values.length, greaterThanOrEqualTo(40));
    expect(shopItems.where((i) => i.accessory != null).length, Accessory.values.length);
    expect(shopItems.where((i) => i.furniture != null).length, Furniture.values.length);
    expect(paintItems.length, AxoPaint.values.length);
    expect(colourKits.length, Furniture.values.length);
  });

  test('only the starter room is free; colours, paints and the rest cost drops', () {
    const free = {Furniture.eggChair, Furniture.rock, Furniture.scallop, Furniture.starfish};
    for (final item in shopItems) {
      final starter = free.contains(item.furniture) || (item.style != null && item.style == item.style!.part.starter);
      expect(item.free, starter, reason: item.id);
    }
    for (final item in [...paintItems, ...colourKits]) {
      expect(item.price, greaterThanOrEqualTo(paintPrice), reason: item.id);
    }
    expect(itemForMorph(AxoMorph.galaxy)!.price, fancyMorphPrice);
    expect(itemForMorph(AxoMorph.sunny)!.price, morphPrice);
  });

  test('the market costs ten times what it did, and a goal earns five', () {
    expect(dropsPerGoal, 5);
    expect(shopItem('wear:bow')!.price, 600);
    expect(shopItem('wear:crown')!.price, 4000);
    expect(paidGoalsADay, 15);
  });

  test('drops: a welcome gift, five per goal and any granted, less what was bought', () {
    expect(dropsBalance(earned: 0, owned: const []), welcomeDrops);
    expect(dropsBalance(earned: 15, owned: const []), welcomeDrops + 15);
    expect(dropsBalance(earned: 15, owned: const ['wear:bow']), welcomeDrops + 15 - 600);
    expect(dropsBalance(earned: 0, owned: const [], granted: 1000), welcomeDrops + 1000);
    // A second copy costs the same again.
    expect(
      dropsBalance(earned: 0, owned: const ['room:beanBag', 'room:beanBag#2'], granted: 5000),
      welcomeDrops + 5000 - 2400,
    );
    // Unknown ids (from a newer version, say) cost nothing here.
    expect(dropsBalance(earned: 0, owned: const ['wear:jetpack']), welcomeDrops);
    // Never below zero, even if goals were un-ticked after shopping.
    expect(dropsBalance(earned: 0, owned: const ['wear:headphones', 'wear:wizardHat']), 0);
  });

  test('the colour chosen at sign-up is yours; the rest are bought', () {
    const profile = UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.blossom);
    expect(profile.baseMorph, AxoMorph.blossom);
    expect(owns(profile, itemForMorph(AxoMorph.blossom)!), isTrue);
    expect(owns(profile, itemForMorph(AxoMorph.mist)!), isFalse);
    expect(owns(profile, shopItem('wear:crown')!), isFalse);
    // Wearing a bought colour doesn't change which one is your own.
    final bought = UserProfile(
      name: 'B',
      petName: 'Pip',
      morph: AxoMorph.galaxy,
      baseMorph: AxoMorph.moss,
      owned: const {'morph:galaxy'},
    );
    expect(owns(bought, itemForMorph(AxoMorph.moss)!), isTrue);
    expect(owns(bought, itemForMorph(AxoMorph.galaxy)!), isTrue);
    expect(owns(bought, itemForMorph(AxoMorph.lilac)!), isFalse);
    // Older profiles: the colour they had is their own.
    expect(UserProfile.fromMap(const {'name': 'B', 'axoMorph': 'sunny'}).baseMorph, AxoMorph.sunny);
    expect(UserProfile.fromMap(const {'name': 'B', 'axoMorph': 'sunny', 'baseMorph': 'moss'}).baseMorph, AxoMorph.moss);
  });

  test('gifts for showing up are never sold, only earned', () {
    const profile = UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist);
    final crown = shopItem('wear:crown')!;
    expect(crown.gift, isTrue);
    expect(owns(profile, crown, shownUp: 99), isFalse);
    expect(owns(profile, crown, shownUp: 100), isTrue);
    // One bought back when gifts were sold is kept, and paid back.
    expect(
      owns(const UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist, owned: {'wear:crown'}), crown),
      isTrue,
    );
    expect(dropsBalance(earned: 0, owned: const ['wear:crown', 'room:heartPillow']), welcomeDrops);
    // An earned gift cushion can go in the room three times.
    expect(copiesOwned(profile, Furniture.heartPillow, shownUp: 3), RoomSetup.maxCopies);
    expect(copiesOwned(profile, Furniture.heartPillow, shownUp: 2), 0);
  });

  test('up to three of a piece; free pieces come three at a time', () {
    UserProfile p(Set<String> owned) => UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist, owned: owned);
    expect(copiesOwned(p({}), Furniture.beanBag), 0);
    expect(nextCopyId(p({}), Furniture.beanBag), 'room:beanBag');
    expect(copiesOwned(p({'room:beanBag'}), Furniture.beanBag), 1);
    expect(nextCopyId(p({'room:beanBag'}), Furniture.beanBag), 'room:beanBag#2');
    expect(copiesOwned(p({'room:beanBag', 'room:beanBag#2', 'room:beanBag#3'}), Furniture.beanBag), 3);
    expect(copiesOwned(p({}), Furniture.starfish), RoomSetup.maxCopies);
    expect(shopItem('room:beanBag#3'), shopItem('room:beanBag'));
  });

  test('paints and furniture colours are bought; own colours are always free', () {
    const plain = UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist);
    expect(ownsPaint(plain, AxoPaint.sage), isFalse);
    expect(ownsPaint(plain.copyWith(), AxoPaint.sage), isFalse);
    const bought = UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist, owned: {'paint:sage', 'tint:eggChair'});
    expect(ownsPaint(bought, AxoPaint.sage), isTrue);
    // Paint put on before paints cost anything stays usable.
    final painted = UserProfile(
      name: 'B',
      petName: 'Pip',
      morph: AxoMorph.mist,
      outfit: const AxoOutfit().painting(AxoPart.gills, AxoPaint.ink),
    );
    expect(ownsPaint(painted, AxoPaint.ink), isTrue);
    expect(canColour(plain, Furniture.eggChair, 0), isTrue);
    expect(canColour(plain, Furniture.eggChair, 2), isFalse);
    expect(canColour(bought, Furniture.eggChair, 2), isTrue);
    expect(canColour(bought, Furniture.rock, 2), isFalse);
  });

  test('videos are counted by UTC day', () {
    final day = utcDayNumber(DateTime.utc(2026, 12, 7, 23, 59));
    expect(utcDayNumber(DateTime.utc(2026, 12, 8, 0, 1)), day + 1);
    final grants = [
      DropGrant(id: 'ad-$day-1', amount: adDrops, source: 'ad'),
      DropGrant(id: 'ad-$day-2', amount: adDrops, source: 'ad'),
      DropGrant(id: 'ad-${day - 1}-1', amount: adDrops, source: 'ad'),
      const DropGrant(id: 'pack-123', amount: 1000, source: 'pack'),
    ];
    expect(adsWatched(grants, day), 2);
  });
}
