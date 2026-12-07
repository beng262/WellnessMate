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
    expect(find.bySemanticsLabel('Bow, 60 drops. Try it'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Bow, 60 drops. Try it'));
    await steps(tester);
    await tester.tap(find.text('Buy for 60'));
    await steps(tester);

    final p = await saved();
    expect(p.owned, contains('wear:bow'));
    expect(p.outfit[AxoSlot.head], Accessory.bow);
    expect(find.text('${welcomeDrops - 60}'), findsOneWidget);
    expect(find.bySemanticsLabel('Bow, Wearing. Try it'), findsOneWidget);
    expect(prefs.getBool('shop_visited'), isTrue);
  });

  testWidgets("can't buy what the drops don't cover", (tester) async {
    await pumpShop(tester, ShopTab.hats);
    await tester.tap(find.bySemanticsLabel('Crown, 400 drops, or free after 100 days. Try it'));
    await steps(tester);
    expect(find.text('Need ${400 - welcomeDrops} more drops'), findsOneWidget);
    await tester.tap(find.text('Need ${400 - welcomeDrops} more drops'));
    await steps(tester);
    expect((await saved()).owned, isEmpty);
  });

  testWidgets('furniture you own can be taken out of the room', (tester) async {
    await pumpShop(tester, ShopTab.room);
    await tester.tap(find.bySemanticsLabel('Pebble, In your room. Try it'));
    await steps(tester);
    await tester.tap(find.text('Take it out'));
    await steps(tester);
    expect((await saved()).room[RoomSlot.floor], isNull);
  });
}

Future<void> steps(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
