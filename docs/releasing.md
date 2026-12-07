# Developing and releasing WellnessMate

## Working locally

Run the app against local Firebase emulators so you never touch real accounts. Needs Node and Java 17+ (Android Studio's bundled Java works).

```bash
cd firestore-tests && npm install && cd ..
firestore-tests/node_modules/.bin/firebase emulators:start --only auth,firestore --project wellnessmate-b4f8f --import=.emulator-data --export-on-exit=.emulator-data
```

In another terminal:

```bash
flutter run --dart-define=USE_FIREBASE_EMULATORS=true
```

The emulators load `firestore.rules`, so the app is checked against the real security rules as you use it. Test accounts and their data are kept in `.emulator-data/` between runs (it isn't committed); without it, the emulators start empty and a device that was signed in stays offline until you sign in again. The emulator UI at http://localhost:4000 shows the data.

### Checks (the same ones CI runs)

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
cd firestore-tests && npm test
```


## One-time setup

### 1. Deploy the Firestore security rules

The rules in `firestore.rules` let each person read and write only their own data and close everything else (including the old shared `daily_tasks` and `example_tasks` collections). The app expects them.

```bash
npm install -g firebase-tools
firebase login
firebase deploy --only firestore:rules
```

### 2. Turn on Crashlytics

In the [Firebase console](https://console.firebase.google.com/project/wellnessmate-b4f8f/crashlytics), open Crashlytics and click **Enable**. Reports only come from release builds.

### 3. Create the upload key (Android)

Google Play signs the app for users; this key only proves uploads come from you. Keep the file and passwords somewhere safe (a password manager). If you lose them, Play support can reset the upload key, but it takes days.

```bash
keytool -genkey -v -keystore ~/keys/wellnessmate-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties` (it's in `.gitignore`, never commit it):

```properties
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=/Users/you/keys/wellnessmate-upload.jks
```

### 4. iOS

Firebase has no iOS app registered yet. Install the FlutterFire CLI and run it once; it registers the iOS app, adds `GoogleService-Info.plist`, and regenerates `lib/firebase_options.dart`:

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=wellnessmate-b4f8f --platforms=android,ios
```

## Each release

1. Bump `version:` in `pubspec.yaml`. The part after `+` is the build number and must go up every upload.
2. Check that CI is green on `master`.
3. Build the bundle:

   ```bash
   flutter build appbundle --release
   ```

4. Upload `build/app/outputs/bundle/release/app-release.aab` to a testing track in the Play Console, then promote it.

## Before the first public release

- Host the privacy policy and terms (drafts in `docs/`) on a page you control and update the links in `lib/core/app_config.dart`.
- Fill in the Play Console **Data safety** form to match the privacy policy: email, name, optional birthday and gender, app activity (goals), journal text, and crash logs; all encrypted in transit; users can request deletion in the app.
- Consider turning on [App Check](https://firebase.google.com/docs/app-check) with Play Integrity so only the real app can reach your Firestore.
