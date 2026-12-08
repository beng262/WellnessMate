import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_repository.dart';
import '../../features/profile/profile_repository.dart';
import '../../features/shop/drops.dart';
import '../../features/profile/user_profile.dart';
import '../providers.dart';
import '../axo/axo_morph.dart';
import 'feedback.dart';

/// Wraps every signed-in screen: rolls the day over when the app comes back
/// after midnight, and repairs a profile that sign-up didn't finish saving.
class SignedInScope extends ConsumerStatefulWidget {
  const SignedInScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SignedInScope> createState() => _SignedInScopeState();
}

class _SignedInScopeState extends ConsumerState<SignedInScope> {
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
    // Signed out: purchases wait for whoever signs in next.
    ref.listen(currentUidProvider, (previous, next) {
      if (next == null) ref.read(dropStoreProvider).stop();
    });
    ref.listen(profileProvider, (previous, next) {
      switch (next) {
        case AsyncData(value: null):
          _repairMissingProfile();
        case AsyncData():
          final uid = ref.read(currentUidProvider);
          if (uid != null) {
            _settled.add(uid);
            // Drop packs bought while the app was closed arrive now.
            ref.read(dropStoreProvider).listen(uid, ref.read(dropsRepositoryProvider));
          }
        default:
          break;
      }
    });

    return widget.child;
  }
}
