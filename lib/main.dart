import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/providers.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicences);

  await Firebase.initializeApp(options: _firebaseOptions());
  await _connectToEmulatorsIfAsked();

  // Crash reports go to Firebase Crashlytics in release builds only.
  final crashlytics = FirebaseCrashlytics.instance;
  await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (!kDebugMode) crashlytics.recordFlutterFatalError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (!kDebugMode) crashlytics.recordError(error, stack, fatal: true);
    return !kDebugMode;
  };

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const WellnessMateApp(),
    ),
  );
}

/// The two bundled fonts ask for their licence to travel with them.
Stream<LicenseEntry> _fontLicences() async* {
  for (final font in const ['Fredoka', 'Nunito']) {
    yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('fonts/$font-OFL.txt'));
  }
}

/// For local development without touching real accounts:
///
///   firebase emulators:start --only auth,firestore
///   flutter run --dart-define=USE_FIREBASE_EMULATORS=true
///
/// Ignored in release builds.
const _useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS') && !kReleaseMode;

/// With the emulators, platforms that have no Firebase app yet (iOS until
/// `flutterfire configure` runs) get stand-in settings, so the app can be tried
/// there before it is registered. Auth and Firestore then only talk to the
/// emulators on this computer.
FirebaseOptions _firebaseOptions() {
  if (_useEmulators && defaultTargetPlatform != TargetPlatform.android) {
    return FirebaseOptions(
      apiKey: DefaultFirebaseOptions.android.apiKey,
      appId: '1:327402994540:ios:00000000000000000000aa',
      messagingSenderId: DefaultFirebaseOptions.android.messagingSenderId,
      projectId: DefaultFirebaseOptions.android.projectId,
    );
  }
  return DefaultFirebaseOptions.currentPlatform;
}

Future<void> _connectToEmulatorsIfAsked() async {
  if (!_useEmulators) return;
  // The Android emulator reaches the computer at 10.0.2.2.
  final host = defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : 'localhost';
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
}
