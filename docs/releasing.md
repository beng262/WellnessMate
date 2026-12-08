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
# Optional: the AdMob app id (see "Videos for drops" below).
admobAppId=ca-app-pub-XXXXXXXXXXXXXXXX~XXXXXXXXXX
```

### 4. Drop packs (in-app products)

In the Play Console, under **Monetise → Products → In-app products**, create three managed products with exactly these ids, and activate them: `drops_small` (1,000 drops), `drops_medium` (3,000) and `drops_large` (8,000). The app reads their names and prices from the store. They can only be bought in a build installed from Play (a testing track counts); add your own account under **Licence testing** to buy without being charged.

Until the products exist, the packs sheet simply shows no packs.

### 5. Videos for drops (AdMob)

Optional. Without it, a release build shows no videos at all (never test ads).

1. In [AdMob](https://admob.google.com), add the Android app and create a **Rewarded** ad unit.
2. Put the app id (`ca-app-pub-...~...`) in `android/key.properties` as `admobAppId`. For iOS, replace `GADApplicationIdentifier` in `ios/Runner/Info.plist`, which still holds Google's sample id.
3. Pass the unit id (`ca-app-pub-.../...`) when building: `--dart-define=ADMOB_REWARDED_ANDROID=...` (and `ADMOB_REWARDED_IOS=...`).
4. In AdMob, under **Privacy & messaging**, publish a European regulations message; the app shows it before the first video where the law asks for consent.

### 6. iOS

Firebase has no iOS app registered yet. Install the FlutterFire CLI and run it once; it registers the iOS app, adds `GoogleService-Info.plist`, and regenerates `lib/firebase_options.dart`:

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=wellnessmate-b4f8f --platforms=android,ios
```

## Each release

1. Bump `version:` in `pubspec.yaml`. The part after `+` is the build number and must go up every upload.
2. Check that CI is green on `master`.
3. Build the bundle (leave the define out if there are no videos):

   ```bash
   flutter build appbundle --release --dart-define=ADMOB_REWARDED_ANDROID=ca-app-pub-XXXXXXXXXXXXXXXX/XXXXXXXXXX
   ```

   Without `android/key.properties` the bundle is signed with the debug key, which Play won't accept.

4. Upload `build/app/outputs/bundle/release/app-release.aab` to a testing track in the Play Console, then promote it.

## Before the first public release

- Host the privacy policy and terms (drafts in `docs/`) on a page you control and update the links in `lib/core/app_config.dart`.
- Deploy `firestore.rules` again (step 1): friends, blocking, reports and drops all depend on the current rules.
- Fill in the Play Console **Data safety** form to match the privacy policy: email, name, optional birthday and gender, app activity (goals), journal text, messages (notes between friends), purchase history, and crash logs; with videos on, also device identifiers and approximate location, shared with Google for advertising; all encrypted in transit; users can request deletion in the app.
- In **App content**, declare ads only if videos are on, set the target age to 13 and over, and answer the content rating questions with "users can interact" (friends' notes), noting that people can block and report.
- Reports land in the `reports` collection in Firestore. Nothing notifies you yet: look there regularly, since Play expects reports to be acted on.
- Consider turning on [App Check](https://firebase.google.com/docs/app-check) with Play Integrity so only the real app can reach your Firestore.
