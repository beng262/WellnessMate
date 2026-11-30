import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellnessmate/app.dart';
import 'package:wellnessmate/core/providers.dart';
import 'package:wellnessmate/core/widgets/axo_avatar.dart';
import 'package:wellnessmate/features/auth/auth_repository.dart';
import 'package:wellnessmate/features/profile/profile_repository.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';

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

  testWidgets('signing in shows Today, signing out goes back to Welcome', (tester) async {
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
        ],
        child: const WellnessMateApp(),
      ),
    );
    await settle(tester);
    expect(find.text('Good morning, Bengi'), findsOneWidget);

    await auth.signOut();
    await settle(tester);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Good morning, Bengi'), findsNothing);

    auth.emit(_FakeUser(uid));
    await settle(tester);
    expect(find.text('Good morning, Bengi'), findsOneWidget);
  });
}
