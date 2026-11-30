**WellnessMate**

Welcome to WellnessMate! This is a personal, passion project, created from scratch including all sprites and animations. 
---

## 🚀 Overview
WellnessMate is a gamified task management and wellness-tracking app built with **Flutter** for the frontend and **Firebase** (Auth, Firestore) on the backend. It features a virtual axolotl companion (“Axo”) that grows and changes based on your daily goal completion, making productivity fun and motivating.

![WlnMate](https://github.com/user-attachments/assets/ad1d9251-5bc0-4b77-8c56-fe9bfdbdf7d5)


## 🛠️ Tech Stack
- **Flutter** (Dart 3) with **Riverpod** for state and **go_router** for navigation
- **Firebase**: Authentication, Cloud Firestore (works offline), Crashlytics
- **flutter_svg** for the axolotl, recoloured per morph from one drawing

### Project layout
```
lib/
  core/        theme and colours, router, shared widgets, day keys
  features/
    auth/      welcome, sign-in, onboarding, account deletion
    goals/     today's list, history calendar, goal data
    journal/   entries and moods
    profile/   the user's profile and axolotl
    settings/  the You tab
test/          unit, repository (fake Firestore) and widget tests
firestore.rules  per-user security rules
docs/        privacy policy and terms drafts, release steps
```

### Data
Everything lives under `users/{uid}`: the profile document, `tasks` (goals), `days/{yyyy-MM-dd}` (what got done each day), and `diary_entries`. `firestore.rules` lets each account touch only its own documents.

## 🎨 Design & Artwork
- All artwork, illustrations, and animations are fully hand-crafted by me.
- UI layouts, icons, and color schemes designed for a calming, playful experience.
- The Axo animations were created using Lottie and custom drawing workflows.

## ⚙️ Features
- **Onboarding Wizard**: Collect user details (name, gender, birthday, pet name, pet color).
- **Virtual Pet**: A customizable axolotl that responds to your productivity.
- **Task Management**: Add, edit, delete, and mark tasks as completed.
- **Gamification**: Earn visual growth and rewards for your Axo.
- **Cloud Sync**: Tasks and progress stored in Firebase—access from any device.
- **Settings & Themes**: Customizable color schemes and preferences.

## 📈 Development Philosophy
WellnessMate is built at a slow and steady pace, focusing on:
1. **Quality over speed**: Every feature is thoughtfully designed and tested.
2. **User-centric design**: Feedback-driven improvements.
3. **Scalability**: A modular codebase ready to grow.

## 🎯 Roadmap
- **Beta release** on Google Play Store
- **Social sharing**: Share achievements with friends
- **Habit analytics**: Visual graphs and reports
- **Dark mode** and additional axolotl skins

## 📦 Getting Started
1. Clone this repo: `git clone https://github.com/beng262/WellnessMate.git`
2. Install dependencies: `flutter pub get`
3. Run on Android: `flutter run` (iOS needs `flutterfire configure` first; see `docs/releasing.md`)
4. Check your work: `flutter analyze`, `flutter test`, and the security rules tests in `firestore-tests/`

Running against local Firebase emulators, releasing, signing and deploying the security rules are covered in [`docs/releasing.md`](docs/releasing.md).

## 🌟 Acknowledgments
Thanks to the Flutter & Firebase communities for their fantastic tools and docs. Special shout-out to everyone who’s tested early builds and given feedback!

---
You can see the protoype using my Figma link: https://www.figma.com/design/cfYIqVr6bICi37Y1FilpQa/Figma-Portfolio?node-id=0-1&t=ScNDVolUz8QFxUXT-1, and I can’t wait to share it with the world on Google Play. Stay tuned!

