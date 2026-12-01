import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../auth/account_service.dart';
import '../auth/auth_repository.dart';

/// Application Data: which account you're signed in with, and deleting it.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final email = ref.watch(authRepositoryProvider).currentUser?.email ?? '';
    final danger = Theme.of(context).colorScheme.error;

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Row(
                children: [
                  BackArrowButton(onPressed: () => context.pop()),
                  const SizedBox(width: 8),
                  Text('Application Data', style: wmText(24, Colors.white, bold: true)),
                ],
              ),
              const SizedBox(height: 16),
              WhiteBox(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Signed in as', style: wmText(14, wm.pale)),
                    const SizedBox(height: 4),
                    Text(email, style: wmText(18, wm.deep)),
                    const SizedBox(height: 12),
                    Text(
                      'Your goals, history, diary and axolotl are saved to this account, '
                      'so they come with you to a new phone.',
                      style: wmText(15, wm.text),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              WhiteBox(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Delete my account', style: wmText(18, danger)),
                    const SizedBox(height: 6),
                    Text(
                      'This deletes your goals, history, diary and axolotl for good. It can\'t be undone.',
                      style: wmText(15, wm.text),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: danger,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        onPressed: () => _confirmDelete(context, ref),
                        child: const Text('Delete account'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
    final wm = context.wm;
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('This deletes your goals, history, diary and axolotl for good. Enter your password to confirm.'),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: true,
            enabled: !_busy,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Password',
              errorText: _error,
              filled: true,
              fillColor: wm.foam,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
            ),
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
