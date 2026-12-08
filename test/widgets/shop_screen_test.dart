import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/core/providers.dart';
import 'package:wellnessmate/core/theme/app_theme.dart';
import 'package:wellnessmate/features/auth/auth_repository.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/shop/catalog.dart';
import 'package:wellnessmate/features/shop/drops.dart';
import 'package:wellnessmate/features/shop/shop_screen.dart';

void main() {
  const uid = 'user-1';
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = FakeFirebaseFirestore();
    await ProfileRepository(db).create(
      uid,
      const UserProfile(name: 'Bengi', petName: 'Pip', morph: AxoMorph.mist),
      today: '2026-11-29',
    );
  });

  Future<void> pumpShop(WidgetTester tester, ShopTab tab) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          firestoreProvider.overrideWithValue(db),
          currentUidProvider.overrideWithValue(uid),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 29, 9, 30)),
          dropStoreProvider.overrideWithValue(_NoStore()),
        ],
        child: MaterialApp(
          theme: AppTheme.build(),
          home: ShopScreen(initialTab: tab),
        ),
      ),
    );
    await steps(tester);
  }

  Future<UserProfile> saved() async => UserProfile.fromMap((await db.collection('users').doc(uid).get()).data()!);

  testWidgets('trying on and buying a bow puts it on and spends the drops', (tester) async {
    await pumpShop(tester, ShopTab.hats);
    expect(find.bySemanticsLabel('Bow, 600 drops. Try it'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Bow, 600 drops. Try it'));
    await steps(tester);
    await tester.tap(find.text('Buy for 600'));
    await steps(tester);

    final p = await saved();
    expect(p.owned, contains('wear:bow'));
    expect(p.outfit[AxoSlot.head], Accessory.bow);
    expect(find.text(dropsText(welcomeDrops - 600)), findsOneWidget);
    expect(find.bySemanticsLabel('Bow, Wearing. Try it'), findsOneWidget);
    expect(prefs.getBool('shop_visited'), isTrue);
  });

  testWidgets("what the drops don't cover offers more drops instead", (tester) async {
    await pumpShop(tester, ShopTab.hats);
    await tester.tap(find.bySemanticsLabel('Headphones, 2,200 drops. Try it'));
    await steps(tester);
    expect(find.text('Costs 2,200 · you have ${dropsText(welcomeDrops)}'), findsOneWidget);
    await tester.tap(find.text('Get ${dropsText(2200 - welcomeDrops)} more'));
    await steps(tester);
    expect(find.text('Get more drops'), findsOneWidget);
    expect(find.text('You need ${dropsText(2200 - welcomeDrops)} more for this.'), findsOneWidget);
    expect(find.text('+$adDrops drops · $adsPerDay of $adsPerDay left today'), findsOneWidget);
    expect((await saved()).owned, isEmpty);
  });

  testWidgets('gifts for showing up are earned, not bought', (tester) async {
    await pumpShop(tester, ShopTab.hats);
    await tester.tap(find.bySemanticsLabel('Crown, a gift after 100 days of showing up. Try it'));
    await steps(tester);
    expect(find.text('A gift on day 100'), findsOneWidget);
    expect(find.text('100 more days of showing up'), findsOneWidget);
    await tester.tap(find.text('A gift on day 100'));
    await steps(tester);
    expect((await saved()).owned, isEmpty);
  });

  testWidgets('furniture you own can be taken out of the room', (tester) async {
    await pumpShop(tester, ShopTab.room);
    await tester.tap(find.bySemanticsLabel('Pebble, In your room. Try it'));
    await steps(tester);
    expect(find.text('Place another'), findsOneWidget);
    await tester.tap(find.text('Take one out'));
    await steps(tester);
    expect((await saved()).room.has(Furniture.rock), isFalse);
  });

  testWidgets('a second copy of a piece is bought and placed beside the first', (tester) async {
    // A pack's worth of drops, so two will do.
    await db.collection('users').doc(uid).collection('drops').doc('pack-1').set({'amount': 1000, 'source': 'pack'});
    await pumpShop(tester, ShopTab.room);
    await tester.tap(find.bySemanticsLabel('Seaweed, 800 drops. Try it'));
    await steps(tester);
    await tester.tap(find.text('Buy for 800'));
    await steps(tester);
    await tester.tap(find.bySemanticsLabel('Seaweed, In your room. Try it'));
    await steps(tester);
    await tester.tap(find.text('Buy another for 800'));
    await steps(tester);
    final p = await saved();
    expect(p.owned, containsAll(['room:seaweed', 'room:seaweed#2']));
    expect(p.room.count(Furniture.seaweed), 2);
    expect(find.text(dropsText(welcomeDrops + 1000 - 1600)), findsOneWidget);
  });

  testWidgets('a paint is tried on the chosen part, then bought for every part', (tester) async {
    await pumpShop(tester, ShopTab.paint);
    await tester.tap(find.bySemanticsLabel('Sage, 300 drops. Try it'));
    await steps(tester);
    await tester.tap(find.text('Buy for 300'));
    await steps(tester);
    final p = await saved();
    expect(p.owned, contains('paint:sage'));
    expect(p.outfit.paintOf(AxoPart.gills), AxoPaint.sage);
    // Owned now: it goes straight on another part.
    await tester.tap(find.text('Tail'));
    await steps(tester);
    await tester.tap(find.bySemanticsLabel('Sage'));
    await steps(tester);
    expect((await saved()).outfit.paintOf(AxoPart.tail), AxoPaint.sage);
  });
}

/// A store with nothing on sale, as in tests and before products exist.
class _NoStore implements DropStore {
  @override
  bool get isTest => false;

  @override
  Future<List<DropPack>> packs() async => const [];

  @override
  Future<bool> buy(DropPack pack) async => false;

  @override
  void listen(String uid, DropsRepository repo) {}

  @override
  void stop() {}

  @override
  Stream<PackNews> get news => const Stream.empty();
}

Future<void> steps(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
