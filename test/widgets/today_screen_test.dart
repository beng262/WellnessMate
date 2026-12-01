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
import 'package:wellnessmate/features/goals/goal_repository.dart';
import 'package:wellnessmate/features/goals/today_screen.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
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
    expect(find.text('0/${starterGoals.length}'), findsOneWidget);
    expect(find.text('${starterGoals.length} goals left!'), findsOneWidget);
    expect(find.bySemanticsLabel('Pip, your axolotl. Tap to say hi.'), findsOneWidget);
    expect(find.bySemanticsLabel('$welcomeDrops drops. Open the shop'), findsOneWidget);
  });

  testWidgets('ticking a goal marks it done for today and the axolotl cheers', (tester) async {
    await pumpToday(tester);
    await tester.tap(find.bySemanticsLabel('Mark "${starterGoals.first}" done'));
    // The tick plays a little burst before the goal leaves the list.
    await steps(tester, 14);

    final day = await db.collection('users').doc(uid).collection('days').doc(today).get();
    expect((day.data()!['done'] as Map).values, [starterGoals.first]);
    expect(find.text('1/${starterGoals.length}'), findsOneWidget);
    expect(find.text('Nice start. I saw that!'), findsOneWidget);
    expect(find.text('${starterGoals.length - 1} goals left!'), findsOneWidget);
    expect(find.bySemanticsLabel('${welcomeDrops + dropsPerGoal} drops. Open the shop'), findsOneWidget);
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
