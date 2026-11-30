import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wellnessmate/core/providers.dart';
import 'package:wellnessmate/core/theme/app_theme.dart';
import 'package:wellnessmate/core/widgets/axo_avatar.dart';
import 'package:wellnessmate/features/auth/auth_repository.dart';
import 'package:wellnessmate/features/goals/goal_repository.dart';
import 'package:wellnessmate/features/goals/today_screen.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';

void main() {
  const uid = 'user-1';
  const today = '2026-11-29';
  late FakeFirebaseFirestore db;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await ProfileRepository(db).create(
      uid,
      const UserProfile(name: 'Bengi', petName: 'Pip', morph: AxoMorph.mist),
      today: today,
    );
  });

  Future<void> pumpToday(WidgetTester tester, {ThemeData? theme}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firestoreProvider.overrideWithValue(db),
          currentUidProvider.overrideWithValue(uid),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 29, 9, 30)),
        ],
        child: MaterialApp(theme: theme ?? AppTheme.light(), home: const TodayScreen()),
      ),
    );
    // The axolotl floats forever, so step time forward instead of settling.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('greets by name and lists the starter goals', (tester) async {
    await pumpToday(tester);
    expect(find.text('Good morning, Bengi'), findsOneWidget);
    for (final title in starterGoals) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('0 of ${starterGoals.length}'), findsOneWidget);
    expect(find.bySemanticsLabel('Pip the axolotl'), findsOneWidget);
  });

  testWidgets('tapping a goal marks it done for today', (tester) async {
    await pumpToday(tester);
    await tester.tap(find.text(starterGoals.first));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final day = await db.collection('users').doc(uid).collection('days').doc(today).get();
    expect((day.data()!['done'] as Map).values, [starterGoals.first]);
    expect(find.text('1 of ${starterGoals.length}'), findsOneWidget);
    expect(find.text('Nice start. I saw that!'), findsOneWidget);
  });

  testWidgets('renders in the night theme', (tester) async {
    await pumpToday(tester, theme: AppTheme.dark());
    expect(find.text('Good morning, Bengi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
