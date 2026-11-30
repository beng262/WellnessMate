// Firebase settings for each platform.
//
// Android matches android/app/google-services.json. iOS has no Firebase app
// yet: run `flutterfire configure` (https://firebase.google.com/docs/flutter/setup)
// to register it, which regenerates this file and adds GoogleService-Info.plist.
//
// These values identify the app to Firebase; they are not secrets. Access to
// data is controlled by firestore.rules.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('WellnessMate has no web build. Run flutterfire configure to add one.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Firebase is not set up for $defaultTargetPlatform yet. Run flutterfire configure.',
        );
    }
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyDKJbg9DhiTKtJXlFTZlBMKWsl9sn-g7Jo',
    appId: '1:327402994540:android:38bf170fa9663483ac1149',
    messagingSenderId: '327402994540',
    projectId: 'wellnessmate-b4f8f',
    storageBucket: 'wellnessmate-b4f8f.firebasestorage.app',
  );
}
