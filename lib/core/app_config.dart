import 'package:flutter/foundation.dart';

/// For local development without touching real accounts:
///
///   firebase emulators:start --only auth,firestore
///   flutter run --dart-define=USE_FIREBASE_EMULATORS=true
///
/// Ignored in release builds. Drop packs are free test purchases then.
const useFirebaseEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS') && !kReleaseMode;

/// Links and settings that change between releases, kept in one place.
abstract final class AppConfig {
  /// Drafts live in `docs/` in this repository. Before launch, move them to a
  /// page you control (for example your GitHub Pages site) and update these.
  static final privacyPolicyUrl = Uri.parse(
    'https://github.com/beng262/WellnessMate/blob/master/docs/privacy-policy.md',
  );
  static final termsUrl = Uri.parse('https://github.com/beng262/WellnessMate/blob/master/docs/terms.md');

  // Rewarded video units, passed to a release build with
  //   --dart-define=ADMOB_REWARDED_ANDROID=ca-app-pub-.../...
  //   --dart-define=ADMOB_REWARDED_IOS=ca-app-pub-.../...
  // Other builds fall back to Google's test units, which always fill and
  // never pay. A release built without its own unit has no videos at all,
  // rather than test ads. The AdMob app ids are separate: `admobAppId` in
  // android/key.properties, and GADApplicationIdentifier in Info.plist.
  static const _unitIos = String.fromEnvironment('ADMOB_REWARDED_IOS');
  static const _unitAndroid = String.fromEnvironment('ADMOB_REWARDED_ANDROID');
  static const _testUnitIos = 'ca-app-pub-3940256099942544/1712485313';
  static const _testUnitAndroid = 'ca-app-pub-3940256099942544/5224354917';

  /// The rewarded video unit for this device, or empty for no videos.
  static String get rewardedUnit {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final own = ios ? _unitIos : _unitAndroid;
    if (own.isNotEmpty || kReleaseMode) return own;
    return ios ? _testUnitIos : _testUnitAndroid;
  }

  /// Whether a short video can be watched for drops.
  static bool get videosOn => rewardedUnit.isNotEmpty;
}
