import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_repository.dart';
import '../../features/auth/onboarding_screen.dart';
import '../../features/auth/sign_in_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/goals/history_screen.dart';
import '../../features/goals/today_screen.dart';
import '../../features/journal/journal_editor_screen.dart';
import '../../features/journal/journal_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../widgets/app_shell.dart';
import '../widgets/splash_view.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const signIn = '/sign-in';
  static const onboarding = '/onboarding';
  static const today = '/today';
  static const journal = '/journal';
  static const history = '/history';
  static const settings = '/settings';
  static const newEntry = '/entry/new';
  static String entry(String id) => '/entry/$id';
}

const _signedOutRoutes = {Routes.welcome, Routes.signIn, Routes.onboarding};

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authStateProvider, (previous, next) => refresh.value++);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final location = state.matchedLocation;
      if (auth is AsyncLoading) {
        return location == Routes.splash ? null : Routes.splash;
      }
      // Read the sign-in state itself: providers derived from it may not have
      // caught up yet while this listener runs.
      final signedIn = switch (auth) {
        AsyncData(:final value) => value != null,
        _ => false,
      };
      if (!signedIn) {
        return _signedOutRoutes.contains(location) ? null : Routes.welcome;
      }
      // Onboarding signs the account in before it finishes saving the
      // profile, so it moves on to Today by itself.
      if (location == Routes.splash || location == Routes.welcome || location == Routes.signIn) {
        return Routes.today;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (context, state) => const SplashView()),
      GoRoute(path: Routes.welcome, builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: Routes.signIn, builder: (context, state) => const SignInScreen()),
      GoRoute(path: Routes.onboarding, builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: Routes.newEntry, builder: (context, state) => const JournalEditorScreen()),
      GoRoute(
        path: '/entry/:id',
        builder: (context, state) => JournalEditorScreen(entryId: state.pathParameters['id']),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.today, builder: (context, state) => const TodayScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.journal, builder: (context, state) => const JournalScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.history, builder: (context, state) => const HistoryScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.settings, builder: (context, state) => const SettingsScreen()),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
