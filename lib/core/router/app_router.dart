import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_repository.dart';
import '../../features/care/breathe_screen.dart';
import '../../features/care/focus_screen.dart';
import '../../features/friends/friends_screen.dart';
import '../../features/auth/onboarding_screen.dart';
import '../../features/auth/sign_in_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/goals/add_goal_screen.dart';
import '../../features/goals/calendar_screen.dart';
import '../../features/goals/today_screen.dart';
import '../../features/journal/journal_editor_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/settings/account_screen.dart';
import '../../features/settings/comfort_screen.dart';
import '../../features/settings/pet_screen.dart';
import '../../features/settings/theme_screen.dart';
import '../../features/shop/catalog.dart';
import '../../features/shop/shop_screen.dart';
import '../widgets/app_shell.dart';
import '../widgets/splash_view.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const signIn = '/sign-in';
  static const onboarding = '/onboarding';
  static const today = '/today';
  static const calendar = '/calendar';
  static const profile = '/profile';
  static const newGoal = '/goal/new';
  static const pet = '/pet';
  static const theme = '/theme';
  static const account = '/account';
  static const newEntry = '/entry/new';
  static const market = '/market';
  static String marketTab(ShopTab tab) => '/market?tab=${tab.name}';
  static const breathe = '/breathe';
  static const focus = '/focus';
  static String focusOn(String goalId) => '/focus?goal=${Uri.encodeQueryComponent(goalId)}';
  static const comfort = '/comfort';
  static const friends = '/friends';
  static String friend(String uid) => '/friends/$uid';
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
      // Everything after signing in. The home screen is the root; the rest
      // open on top of it so back always leads home.
      ShellRoute(
        builder: (context, state, child) => SignedInScope(child: child),
        routes: [
          GoRoute(path: Routes.today, builder: (context, state) => const TodayScreen()),
          GoRoute(path: Routes.calendar, builder: (context, state) => const CalendarScreen()),
          GoRoute(path: Routes.profile, builder: (context, state) => const ProfileScreen()),
          GoRoute(path: Routes.newGoal, builder: (context, state) => const AddGoalScreen()),
          GoRoute(path: Routes.pet, builder: (context, state) => const PetScreen()),
          GoRoute(path: Routes.theme, builder: (context, state) => const ThemeScreen()),
          GoRoute(path: Routes.account, builder: (context, state) => const AccountScreen()),
          GoRoute(path: Routes.newEntry, builder: (context, state) => const JournalEditorScreen()),
          GoRoute(path: Routes.breathe, builder: (context, state) => const BreatheScreen()),
          GoRoute(
            path: Routes.focus,
            builder: (context, state) => FocusScreen(goalId: state.uri.queryParameters['goal']),
          ),
          GoRoute(path: Routes.comfort, builder: (context, state) => const ComfortScreen()),
          GoRoute(path: Routes.friends, builder: (context, state) => const FriendsScreen()),
          GoRoute(
            path: '/friends/:uid',
            builder: (context, state) => FriendRoomScreen(uid: state.pathParameters['uid']!),
          ),
          GoRoute(
            path: Routes.market,
            builder: (context, state) => ShopScreen(
              initialTab: ShopTab.values.asNameMap()[state.uri.queryParameters['tab']] ?? ShopTab.colours,
            ),
          ),
          GoRoute(
            path: '/entry/:id',
            builder: (context, state) => JournalEditorScreen(entryId: state.pathParameters['id']),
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
