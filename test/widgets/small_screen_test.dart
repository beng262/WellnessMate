import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellnessmate/app.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/providers.dart';
import 'package:wellnessmate/core/theme/app_theme.dart';
import 'package:wellnessmate/features/auth/auth_repository.dart';
import 'package:wellnessmate/features/care/breathe_screen.dart';
import 'package:wellnessmate/features/care/focus_screen.dart';
import 'package:wellnessmate/features/friends/friends_screen.dart';
import 'package:wellnessmate/features/goals/add_goal_screen.dart';
import 'package:wellnessmate/features/goals/calendar_screen.dart';
import 'package:wellnessmate/features/goals/goal_repository.dart';
import 'package:wellnessmate/features/goals/habit_sheets.dart';
import 'package:wellnessmate/features/goals/today_screen.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/profile_screen.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/settings/comfort_screen.dart';
import 'package:wellnessmate/features/settings/pet_screen.dart';
import 'package:wellnessmate/features/settings/theme_screen.dart';
import 'package:wellnessmate/features/shop/catalog.dart';
import 'package:wellnessmate/features/shop/drops.dart';
import 'package:wellnessmate/features/shop/get_drops_sheet.dart';
import 'package:wellnessmate/features/shop/shop_screen.dart';

class _NoStore implements DropStore {
  @override
  bool get isTest => false;

  @override
  Future<List<DropPack>> packs() async => const [];

  @override
  void listen(String uid, DropsRepository repo) {}

  @override
  void stop() {}

  @override
  Stream<PackNews> get news => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _profile = UserProfile(name: 'Bengisu', petName: 'Pip', morph: AxoMorph.mist);

/// A page with one button, which opens a sheet.
class _Opener extends StatelessWidget {
  const _Opener(this.open);

  final void Function(BuildContext) open;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(onPressed: () => open(context), child: const Text('open')),
    ),
  );
}

/// The app's own fonts: the test font's letters are far wider, and nothing
/// would fit.
Future<void> _loadFonts() async {
  for (final (family, files) in [
    ('Fredoka', ['Fredoka-Medium', 'Fredoka-SemiBold', 'Fredoka-Bold']),
    ('Nunito', ['Nunito-Regular', 'Nunito-SemiBold', 'Nunito-Bold', 'Nunito-ExtraBold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('fonts/$file.ttf').readAsBytesSync())));
    }
    await loader.load();
  }
}

void main() {
  const uid = 'user-1';
  const today = '2026-11-29';

  final screens = <String, Widget Function()>{
    'home': () => const TodayScreen(),
    'the calendar': () => const CalendarScreen(),
    'the profile': () => const ProfileScreen(),
    'a new goal': () => const AddGoalScreen(),
    'pet and me': () => const PetScreen(),
    'themes': () => const ThemeScreen(),
    'comfort': () => const ComfortScreen(),
    'friends': () => const FriendsScreen(),
    'breathing': () => const BreatheScreen(),
    'focus': () => const FocusScreen(),
    for (final tab in ShopTab.values) 'the market, ${tab.label}': () => ShopScreen(initialTab: tab),
    'the sheet for a new level': () =>
        _Opener((c) => showGrowthSheet(c, AxoStage.teen, shownUp: 14, profile: _profile)),
    'the list of levels': () => _Opener((c) => showGrowingUpSheet(c, shownUp: 14, profile: _profile)),
    'the sheet for more drops': () => _Opener((c) => showGetDropsSheet(c)),
  };

  // The smallest phone still about, and the biggest the text is let grow.
  for (final scale in const [1.0, maxTextScale]) {
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('$name fits a small phone with text at $scale', (tester) async {
        await _loadFonts();
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final db = FakeFirebaseFirestore();
        await ProfileRepository(db).create(uid, _profile, today: today);
        tester.view.physicalSize = const Size(640, 1136);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);

        Future<void> steps() async {
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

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
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: screen(),
            ),
          ),
        );
        await steps();
        if (find.text('open').evaluate().isNotEmpty) {
          await tester.tap(find.text('open'));
          await steps();
        }
        // Anything cut off is reported as an error, which fails the test.
        expect(tester.takeException(), isNull);
        // Let timers that are still waiting run out.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      });
    }
  }
}
