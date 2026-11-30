import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_repository.dart';
import '../../features/profile/profile_repository.dart';
import '../../features/profile/user_profile.dart';
import '../providers.dart';
import 'axo_avatar.dart';
import 'feedback.dart';

/// The signed-in app: four tabs with a bar along the bottom.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final AppLifecycleListener _lifecycle;

  /// Accounts whose profile this session has seen, or already tried to repair.
  final _settled = <String>{};

  @override
  void initState() {
    super.initState();
    // Coming back to the app after midnight should show a fresh day.
    _lifecycle = AppLifecycleListener(onResume: () => ref.read(todayProvider.notifier).refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// If sign-up was interrupted between creating the account and saving the
  /// profile, finish the job with defaults so the app still works.
  ///
  /// Only for a profile this session has never seen: one that existed and
  /// then disappeared is being deleted, and must not come back.
  void _repairMissingProfile() {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || !_settled.add(user.uid)) return;
    final name = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email ?? '').split('@').first;
    ref
        .read(profileRepositoryProvider)
        .create(
          user.uid,
          UserProfile(name: name, petName: UserProfile.defaultPetName, morph: AxoMorph.mist),
          today: ref.read(todayProvider),
        )
        .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileProvider, (previous, next) {
      switch (next) {
        case AsyncData(value: null):
          _repairMissingProfile();
        case AsyncData():
          final uid = ref.read(currentUidProvider);
          if (uid != null) _settled.add(uid);
        default:
          break;
      }
    });

    final shell = widget.shell;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.water_outlined), selectedIcon: Icon(Icons.water), label: 'Today'),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Journal',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'History',
          ),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'You'),
        ],
      ),
    );
  }
}
