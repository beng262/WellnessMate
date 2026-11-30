import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_mode.dart';
import '../../core/widgets/axo_avatar.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/text_prompt.dart';
import '../auth/account_service.dart';
import '../auth/auth_repository.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = switch (ref.watch(profileProvider)) {
      AsyncData(value: final UserProfile p) => p,
      _ => null,
    };
    final themeMode = ref.watch(themeModeProvider);
    final email = ref.watch(authRepositoryProvider).currentUser?.email;

    void save(UserProfile updated) {
      final uid = ref.read(currentUidProvider);
      if (uid == null) return;
      ref
          .read(profileRepositoryProvider)
          .update(uid, updated)
          .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('You')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          if (profile != null) _ProfileCard(profile: profile, email: email),
          const SizedBox(height: 24),
          const _SectionTitle('Your axolotl'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Name'),
                  subtitle: Text(profile?.petName ?? ''),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: profile == null
                      ? null
                      : () async {
                          final name = await _askText(
                            context,
                            title: "Your axolotl's name",
                            initial: profile.petName,
                            maxLength: UserProfile.maxPetNameLength,
                          );
                          if (name != null) save(profile.copyWith(petName: name));
                        },
                ),
                const Divider(indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final morph in AxoMorph.values)
                        ChoiceChip(
                          avatar: CircleAvatar(backgroundColor: morph.body, radius: 10),
                          label: Text(morph.label),
                          selected: profile?.morph == morph,
                          showCheckmark: false,
                          onSelected: profile == null ? null : (_) => save(profile.copyWith(morph: morph)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Preferences'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Your name'),
                  subtitle: Text(profile?.name ?? ''),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: profile == null
                      ? null
                      : () async {
                          final name = await _askText(
                            context,
                            title: 'Your name',
                            initial: profile.name,
                            maxLength: UserProfile.maxNameLength,
                          );
                          if (name != null) save(profile.copyWith(name: name));
                        },
                ),
                const Divider(indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Appearance', style: Theme.of(context).textTheme.bodyLarge),
                      const SizedBox(height: 10),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                          ButtonSegment(value: ThemeMode.light, label: Text('Day')),
                          ButtonSegment(value: ThemeMode.dark, label: Text('Night')),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('About'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => launchUrl(AppConfig.privacyPolicyUrl, mode: LaunchMode.externalApplication),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => launchUrl(AppConfig.termsUrl, mode: LaunchMode.externalApplication),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Licenses'),
                  onTap: () => showLicensePage(context: context, applicationName: 'WellnessMate'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Account'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sign out'),
                  onTap: () => ref.read(authRepositoryProvider).signOut(),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
                  title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  onTap: () => _confirmDelete(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final service = ref.read(accountServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    final dataDeleted = await showDialog<bool>(context: context, builder: (context) => const _DeleteAccountDialog());
    if (dataDeleted != true) return;
    try {
      // Signs out: the app moves to the welcome screen by itself.
      await service.deleteSignIn();
    } catch (e, stack) {
      reportError(null, e, stack);
      messenger.showSnackBar(
        const SnackBar(content: Text("Your data is deleted, but the sign-in wasn't. Try Delete account again.")),
      );
    }
  }
}

/// Owns its password field, so the controller outlives the closing animation.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountServiceProvider).deleteData(password: _password.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (e, stack) {
      reportError(null, e, stack);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = "Couldn't delete everything. Check your connection and try again.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('This deletes your goals, history, journal and axolotl for good. Enter your password to confirm.'),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: true,
            enabled: !_busy,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(labelText: 'Password', errorText: _error),
            onSubmitted: (_) => _busy ? null : _delete(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: _busy ? null : _delete,
          child: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Delete'),
        ),
      ],
    );
  }
}

Future<String?> _askText(
  BuildContext context, {
  required String title,
  required String initial,
  required int maxLength,
}) {
  return showTextPrompt(
    context,
    title: title,
    initial: initial,
    maxLength: maxLength,
    capitalization: TextCapitalization.words,
  );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.email});

  final UserProfile profile;
  final String? email;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.pond.water, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          AxoAvatar(morph: profile.morph, height: 84),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(profile.name, style: text.titleLarge),
                Text('with ${profile.petName}', style: text.bodyLarge),
                if (email != null) Text(email!, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
