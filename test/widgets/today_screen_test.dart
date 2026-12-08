import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellnessmate/core/providers.dart';
import 'package:wellnessmate/core/theme/app_theme.dart';
import 'package:wellnessmate/core/theme/wm_palette.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/features/auth/auth_repository.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/goals/goal_repository.dart';
import 'package:wellnessmate/features/goals/today_screen.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/room/room_view.dart';
import 'package:wellnessmate/features/shop/catalog.dart';

void main() {
  const uid = 'user-1';
  const today = '2026-11-29';
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = FakeFirebaseFirestore();
    await ProfileRepository(db).create(
      uid,
      const UserProfile(name: 'Bengi', petName: 'Pip', morph: AxoMorph.mist),
      today: today,
    );
  });

  Future<void> pumpToday(WidgetTester tester, {AppColorTheme theme = AppColorTheme.oceanBlue}) async {
    // A phone-sized screen, so the whole list fits under the check-in card.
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
        child: MaterialApp(theme: AppTheme.build(theme), home: const TodayScreen()),
      ),
    );
    // The axolotl is always moving, so step time forward instead of settling.
    await steps(tester);
  }

  testWidgets('greets by name and lists the starter goals', (tester) async {
    await pumpToday(tester);
    expect(find.text('Good morning, Bengi!'), findsOneWidget);
    for (final title in starterGoals) {
      expect(find.text(title), findsOneWidget);
    }
    // The count is painted twice (grey, and white where the fill is under
    // it), so check what a screen reader hears.
    expect(find.bySemanticsLabel('0 of ${starterGoals.length} goals done today'), findsOneWidget);
    expect(find.text('${starterGoals.length} goals left'), findsOneWidget);
    expect(find.bySemanticsLabel('Pip, your axolotl. Tap to say hi, or stroke to pet.'), findsOneWidget);
    expect(find.bySemanticsLabel('${dropsText(welcomeDrops)} drops. Open the market'), findsOneWidget);
  });

  testWidgets('tapping a chair sends the axolotl for a nap, and a tap wakes it', (tester) async {
    await pumpToday(tester);
    final layout = RoomLayout(const Size(402, 874), 0);
    await tester.tapAt(layout.at(68, 236));
    await steps(tester);
    expect(find.bySemanticsLabel('Pip, your axolotl. Tap to say hi, or stroke to pet.'), findsNothing);
    expect(find.text('Pip curls up for a little nap.'), findsOneWidget);
    await tester.tapAt(layout.at(200, 200));
    await steps(tester);
    // Still swimming back out of the chair.
    expect(find.bySemanticsLabel('Pip, your axolotl. Tap to say hi, or stroke to pet.'), findsNothing);
    await steps(tester, 14);
    expect(find.bySemanticsLabel('Pip, your axolotl. Tap to say hi, or stroke to pet.'), findsOneWidget);
  });

  testWidgets('holding a piece picks it up; it moves, and Done saves the room', (tester) async {
    await pumpToday(tester);
    final layout = RoomLayout(const Size(402, 874), 0);
    final gesture = await tester.startGesture(layout.at(112, 288));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(Offset(60 * layout.scale, 0));
    await tester.pump();
    await gesture.up();
    await steps(tester);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Pebble'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await steps(tester);
    final room = UserProfile.fromMap((await db.collection('users').doc(uid).get()).data()!).room;
    final rock = room.pieces.firstWhere((p) => p.furniture == Furniture.rock);
    expect(rock.at.dx, greaterThan(150));
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('ticking a goal marks it done for today and the axolotl cheers', (tester) async {
    await pumpToday(tester);
    await tester.tap(find.bySemanticsLabel('Mark "${starterGoals.first}" done'));
    // The tick plays a little burst before the goal leaves the list.
    await steps(tester, 14);

    final day = await db.collection('users').doc(uid).collection('days').doc(today).get();
    expect((day.data()!['done'] as Map).values, [starterGoals.first]);
    expect(find.bySemanticsLabel('1 of ${starterGoals.length} goals done today'), findsOneWidget);
    expect(find.text('Nice start. I saw that!'), findsOneWidget);
    expect(find.text('${starterGoals.length - 1} goals left'), findsOneWidget);
    expect(find.bySemanticsLabel('${dropsText(welcomeDrops + dropsPerGoal)} drops. Open the market'), findsOneWidget);
  });

  testWidgets('the morning check-in saves how you feel and the axolotl answers', (tester) async {
    await pumpToday(tester);
    expect(find.text('How are you feeling today?'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Low'));
    await steps(tester);

    final day = await db.collection('users').doc(uid).collection('days').doc(today).get();
    expect(day.data()!['mood'], 'sad');
    expect(find.text('Thanks for telling me. One small thing is plenty today.'), findsOneWidget);
    // On a hard day it offers a breather or a rest day instead.
    expect(find.text('Go easy on yourself today'), findsOneWidget);
  });

  testWidgets('renders in every colour theme', (tester) async {
    for (final theme in AppColorTheme.values) {
      await pumpToday(tester, theme: theme);
      expect(find.text(starterGoals.first), findsOneWidget, reason: theme.label);
      expect(tester.takeException(), isNull, reason: theme.label);
    }
  });
}

Future<void> steps(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
