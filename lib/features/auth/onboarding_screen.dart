import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/axo_avatar.dart';
import '../../core/widgets/feedback.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import 'auth_repository.dart';

/// Sign-up, one question at a time: your name, your axolotl, a little about
/// you (optional), then the account itself.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _stepCount = 4;
  static const minPasswordLength = 8;

  int _step = 0;
  final _name = TextEditingController();
  final _petName = TextEditingController(text: UserProfile.defaultPetName);
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _accountForm = GlobalKey<FormState>();
  AxoMorph _morph = AxoMorph.mist;
  DateTime? _birthday;
  String? _gender;
  bool _oldEnough = false;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _petName.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
    0 => _name.text.trim().isNotEmpty,
    1 => _petName.text.trim().isNotEmpty,
    _ => true,
  };

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step < _stepCount - 1) {
      setState(() => _step++);
    } else {
      _createAccount();
    }
  }

  void _back() {
    if (_step == 0) {
      context.go(Routes.welcome);
    } else {
      setState(() {
        _step--;
        _error = null;
      });
    }
  }

  Future<void> _createAccount() async {
    if (!_accountForm.currentState!.validate()) return;
    if (!_oldEnough) {
      setState(() => _error = 'WellnessMate is for people 13 and older.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final name = _name.text.trim();
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .signUp(email: _email.text, password: _password.text, displayName: name);
      await ref
          .read(profileRepositoryProvider)
          .create(
            user.uid,
            UserProfile(
              name: name,
              petName: _petName.text.trim(),
              morph: _morph,
              birthday: _birthday,
              gender: _gender,
            ),
            today: ref.read(todayProvider),
          );
      if (mounted) context.go(Routes.today);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e, stack) {
      // The account exists; the app fills in a default profile if this failed.
      reportError(null, e, stack);
      if (mounted) context.go(Routes.today);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Back', onPressed: _back),
          title: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_step + 1) / _stepCount,
              minHeight: 8,
              backgroundColor: context.pond.line,
              color: scheme.primary,
            ),
          ),
          actions: const [SizedBox(width: 56)],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      children: switch (_step) {
                        0 => _nameStep(),
                        1 => _axoStep(),
                        2 => _aboutStep(),
                        _ => _accountStep(),
                      },
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  children: [
                    if (_step == 2)
                      TextButton(
                        onPressed: () => setState(() {
                          _birthday = null;
                          _gender = null;
                          _step++;
                        }),
                        child: const Text('Skip'),
                      ),
                    FilledButton(
                      onPressed: _canContinue && !_busy ? _next : null,
                      child: _busy
                          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                          : Text(_step == _stepCount - 1 ? 'Create account' : 'Continue'),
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

  Widget _title(String title, [String? subtitle]) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.headlineMedium),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle, style: text.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }

  List<Widget> _nameStep() => [
    _title('What should we call you?', 'Your axolotl will greet you by this name.'),
    TextField(
      controller: _name,
      autofocus: true,
      maxLength: UserProfile.maxNameLength,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.givenName],
      decoration: const InputDecoration(labelText: 'Your name'),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _canContinue ? _next() : null,
    ),
  ];

  List<Widget> _axoStep() => [
    _title('Meet your axolotl', 'Pick a colour and give them a name.'),
    Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(color: context.pond.water, borderRadius: BorderRadius.circular(24)),
        child: Center(
          child: FloatingAxo(morph: _morph, height: 150, semanticLabel: '${_morph.label} axolotl'),
        ),
      ),
    ),
    const SizedBox(height: 16),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final morph in AxoMorph.values)
          ChoiceChip(
            avatar: CircleAvatar(backgroundColor: morph.body, radius: 10),
            label: Text(morph.label),
            selected: _morph == morph,
            showCheckmark: false,
            onSelected: (_) => setState(() => _morph = morph),
          ),
      ],
    ),
    const SizedBox(height: 20),
    TextField(
      controller: _petName,
      maxLength: UserProfile.maxPetNameLength,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(labelText: "Your axolotl's name"),
      onChanged: (_) => setState(() {}),
    ),
  ];

  List<Widget> _aboutStep() {
    final birthday = _birthday;
    return [
      _title('A little about you', 'Both are optional. Your axolotl likes to celebrate birthdays.'),
      OutlinedButton.icon(
        icon: const Icon(Icons.cake_outlined),
        label: Text(birthday == null ? 'Add your birthday' : DateFormat.yMMMMd().format(birthday)),
        onPressed: () async {
          final now = ref.read(clockProvider)();
          final picked = await showDatePicker(
            context: context,
            initialDate: birthday ?? DateTime(now.year - 20, now.month, now.day),
            firstDate: DateTime(1900),
            lastDate: now,
            initialEntryMode: DatePickerEntryMode.calendarOnly,
          );
          if (picked != null) setState(() => _birthday = picked);
        },
      ),
      const SizedBox(height: 24),
      Text('Gender', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (value, label) in const [
            ('female', 'Woman'),
            ('male', 'Man'),
            ('nonbinary', 'Non-binary'),
            (null, 'Prefer not to say'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _gender == value,
              onSelected: (_) => setState(() => _gender = value),
            ),
        ],
      ),
    ];
  }

  List<Widget> _accountStep() {
    final scheme = Theme.of(context).colorScheme;
    return [
      _title('Save your progress', 'An account keeps ${_petName.text.trim()} safe across phones.'),
      Form(
        key: _accountForm,
        child: AutofillGroup(
          child: Column(
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value) ? null : 'Enter a valid email address';
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _hidePassword,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: 'At least $minPasswordLength characters',
                  suffixIcon: IconButton(
                    tooltip: _hidePassword ? 'Show password' : 'Hide password',
                    icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  ),
                ),
                validator: (v) =>
                    (v ?? '').length < minPasswordLength ? 'Use at least $minPasswordLength characters' : null,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      CheckboxListTile(
        value: _oldEnough,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: const Text("I'm 13 or older"),
        onChanged: (v) => setState(() => _oldEnough = v ?? false),
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('By creating an account you agree to the ', style: Theme.of(context).textTheme.bodySmall),
          _link('Terms', AppConfig.termsUrl),
          Text(' and ', style: Theme.of(context).textTheme.bodySmall),
          _link('Privacy Policy', AppConfig.privacyPolicyUrl),
          Text('.', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(_error!, style: TextStyle(color: scheme.error)),
      ],
    ];
  }

  Widget _link(String label, Uri url) {
    return InkWell(
      onTap: () => launchUrl(url, mode: LaunchMode.externalApplication),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}
