import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellnessmate/app.dart';
import 'package:wellnessmate/core/providers.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/features/auth/auth_repository.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/shop/drops.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  String? get email => 'pip@example.com';

  @override
  String? get displayName => 'Bengi';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Sign-in state the test controls by hand.
class _FakeAuth implements AuthRepository {
  final _changes = StreamController<User?>.broadcast();
  User? _user;

  void emit(User? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  Stream<User?> authStateChanges() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  User? get currentUser => _user;

  @override
  Future<void> signOut() async => emit(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const uid = 'user-1';

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('signing in shows home, signing out goes back to Welcome', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = FakeFirebaseFirestore();
    await ProfileRepository(db).create(
      uid,
      const UserProfile(name: 'Bengi', petName: 'Pip', morph: AxoMorph.mist),
      today: '2026-11-29',
    );
    final auth = _FakeAuth()..emit(_FakeUser(uid));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          firestoreProvider.overrideWithValue(db),
          authRepositoryProvider.overrideWithValue(auth),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 29, 9)),
          dropStoreProvider.overrideWithValue(_NoStore()),
        ],
        child: const WellnessMateApp(),
      ),
    );
    await settle(tester);
    expect(find.text('Good morning, Bengi!'), findsOneWidget);

    await auth.signOut();
    await settle(tester);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Good morning, Bengi!'), findsNothing);

    auth.emit(_FakeUser(uid));
    await settle(tester);
    expect(find.text('Good morning, Bengi!'), findsOneWidget);
  });

  for (final calm in [false, true]) {
    testWidgets("the phone's text size is followed up to 1.3 times${calm ? ', with calm motion on too' : ''}", (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'comfort.calmMotion': calm});
      final prefs = await SharedPreferences.getInstance();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
            authRepositoryProvider.overrideWithValue(_FakeAuth()),
            dropStoreProvider.overrideWithValue(_NoStore()),
          ],
          child: const WellnessMateApp(),
        ),
      );
      await settle(tester);
      final screen = tester.element(find.text('Get Started'));
      expect(MediaQuery.textScalerOf(screen).scale(10), closeTo(10 * maxTextScale, 0.01));
      expect(MediaQuery.disableAnimationsOf(screen), calm);
    });
  }
}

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
