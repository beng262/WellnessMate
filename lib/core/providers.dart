import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'day.dart';

/// Services the app talks to. Each is a provider so tests can swap in fakes.
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

/// Loaded once in `main` and passed in with an override.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider in main'),
);

/// The current time. Tests override it to pin "today".
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's day key. Rolls over at local midnight, and [TodayNotifier.refresh]
/// catches up after the app was asleep in the background.
final todayProvider = NotifierProvider<TodayNotifier, String>(TodayNotifier.new);

class TodayNotifier extends Notifier<String> {
  Timer? _midnight;

  @override
  String build() {
    ref.onDispose(() => _midnight?.cancel());
    final now = ref.watch(clockProvider)();
    _schedule(now);
    return dayKey(now);
  }

  void refresh() {
    final now = ref.read(clockProvider)();
    final key = dayKey(now);
    if (key != state) state = key;
    _schedule(now);
  }

  void _schedule(DateTime now) {
    _midnight?.cancel();
    final wait = nextMidnight(now).difference(now) + const Duration(seconds: 1);
    _midnight = Timer(wait, refresh);
  }
}
