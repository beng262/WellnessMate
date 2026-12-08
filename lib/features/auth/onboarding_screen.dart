import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/axo/axo_morph.dart';
import '../../core/widgets/feedback.dart';
import '../../core/axo/living_axo.dart';
import '../../core/widgets/wm.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import 'auth_repository.dart';
import '../../core/theme/comfort_settings.dart';

enum _Step { name, gender, birthday, email, password, axo, axoName }

/// Sign-up, one big question at a time on the blue-pink-purple sky:
/// name, gender, birthday, email, password, your axo's colour and name.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static const minPasswordLength = 8;
  static const minimumAge = 13;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _Step _step = _Step.name;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _petName = TextEditingController(text: UserProfile.defaultPetName);
  final _day = TextEditingController();
  final _month = TextEditingController();
  final _year = TextEditingController();

  String? _gender;
  bool _genderChosen = false;
  AxoMorph? _morph;
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm, _petName, _day, _month, _year]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------- Checks ----------------

  DateTime? get _birthday {
    final d = int.tryParse(_day.text), m = int.tryParse(_month.text), y = int.tryParse(_year.text);
    if (d == null || m == null || y == null || y < 1900) return null;
    final date = DateTime(y, m, d);
    // DateTime rolls 31 Feb over to March; that's not a real birthday.
    if (date.year != y || date.month != m || date.day != d) return null;
    if (date.isAfter(ref.read(clockProvider)())) return null;
    return date;
  }

  int _ageOn(DateTime birthday, DateTime now) {
    var age = now.year - birthday.year;
    if (now.month < birthday.month || (now.month == birthday.month && now.day < birthday.day)) age--;
    return age;
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _canContinue => switch (_step) {
    _Step.name => _name.text.trim().isNotEmpty,
    _Step.gender => _genderChosen,
    _Step.birthday => _birthday != null,
    _Step.email => _email.text.trim().isNotEmpty,
    _Step.password => _password.text.isNotEmpty && _confirm.text.isNotEmpty,
    _Step.axo => _morph != null,
    _Step.axoName => _petName.text.trim().isNotEmpty,
  };

  /// Why the current step can't move on yet, or null if it can.
  String? _problem() {
    switch (_step) {
      case _Step.birthday:
        final birthday = _birthday;
        if (birthday == null) return 'That date doesn\'t look right.';
        if (_ageOn(birthday, ref.read(clockProvider)()) < OnboardingScreen.minimumAge) {
          return 'WellnessMate is for people ${OnboardingScreen.minimumAge} and older.';
        }
      case _Step.email:
        if (!_emailPattern.hasMatch(_email.text.trim())) return 'Please enter a valid email.';
      case _Step.password:
        if (_password.text.length < OnboardingScreen.minPasswordLength) {
          return 'Password must be at least ${OnboardingScreen.minPasswordLength} characters.';
        }
        if (_password.text != _confirm.text) return 'Passwords do not match.';
      default:
        break;
    }
    return null;
  }

  // ---------------- Moving between steps ----------------

  void _continue() {
    if (!_canContinue || _busy) return;
    final problem = _problem();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (_step == _Step.axoName) {
      _createAccount();
      return;
    }
    setState(() {
      _error = null;
      _step = _Step.values[_step.index + 1];
    });
  }

  void _back() {
    if (_busy) return;
    if (_step == _Step.name) {
      context.canPop() ? context.pop() : context.go(Routes.welcome);
      return;
    }
    setState(() {
      _error = null;
      _step = _Step.values[_step.index - 1];
    });
  }

  Future<void> _createAccount() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = 'Creating your account...';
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
              morph: _morph ?? AxoMorph.mist,
              birthday: _birthday,
              gender: _gender,
            ),
            today: ref.read(todayProvider),
          );
      if (mounted) context.go(Routes.today);
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        // Take them back to the question that needs fixing.
        if (e.code == 'email-already-in-use' || e.code == 'invalid-email') _step = _Step.email;
        if (e.code == 'weak-password') _step = _Step.password;
      });
    } catch (e, stack) {
      // The account exists; the app fills in a default profile if this failed.
      reportError(null, e, stack);
      if (mounted) context.go(Routes.today);
    }
  }

  // ---------------- Layout ----------------

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final last = _step == _Step.axoName;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SkyBackground(
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 30),
                _ProgressBar(value: _step.index / _Step.values.length),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: KeyedSubtree(key: ValueKey(_step), child: _content(width)),
                      ),
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_error!, textAlign: TextAlign.center, style: wmText(18, Colors.white)),
                    ),
                  ),
                if (last && !keyboardOpen) const _TermsLine(),
                SizedBox(
                  width: math.min(width, 330),
                  height: 50,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(left: 0, child: BackArrowButton(size: 30, onPressed: _back)),
                      WhiteButton(
                        label: last ? 'Finish!' : 'Continue',
                        width: 230,
                        radius: 20,
                        fontSize: 26,
                        shadow: false,
                        busy: _busy,
                        onPressed: _canContinue ? _continue : null,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: keyboardOpen ? 16 : 60),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(double width) {
    final question = wmText(math.min(40, width * 0.1), Colors.white, bold: true);
    Widget ask(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Semantics(
        header: true,
        child: Text(text, style: question, textAlign: TextAlign.center),
      ),
    );

    switch (_step) {
      case _Step.name:
        return Column(
          children: [
            ask('What is your name?'),
            _InputPill(
              controller: _name,
              hint: 'Write your name here...',
              autofocus: true,
              capitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              maxLength: UserProfile.maxNameLength,
              onChanged: () => setState(() {}),
              onSubmitted: _continue,
            ),
          ],
        );

      case _Step.gender:
        void pick(String? value) => setState(() {
          _gender = value;
          _genderChosen = true;
        });
        return Column(
          children: [
            ask('What is your gender?'),
            _GenderOption(
              label: 'Female',
              textColor: const Color(0xFFA4D3FF),
              selectedColor: signUpProgressBlue,
              selected: _genderChosen && _gender == 'female',
              onTap: () => pick('female'),
            ),
            const SizedBox(height: 30),
            _GenderOption(
              label: 'Male',
              textColor: const Color(0xFFFFA8F6),
              selectedColor: const Color(0xFFFF63EF),
              selected: _genderChosen && _gender == 'male',
              onTap: () => pick('male'),
            ),
            const SizedBox(height: 30),
            _GenderOption(
              label: 'Non-binary',
              textGradient: skyTextGradient,
              selectedGradient: const LinearGradient(
                colors: [Color(0xFF69B7FF), Color(0xFFB4A8FA), Color(0xFFFF9AF5)],
              ),
              selected: _genderChosen && _gender == 'nonbinary',
              onTap: () => pick('nonbinary'),
            ),
            const SizedBox(height: 10),
            Semantics(
              button: true,
              selected: _genderChosen && _gender == null,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => pick(null),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: _genderChosen && _gender == null ? Colors.white24 : Colors.transparent,
                  ),
                  child: Text('Prefer not to say', style: wmText(20, Colors.white)),
                ),
              ),
            ),
          ],
        );

      case _Step.birthday:
        return Column(
          children: [
            ask('When is your birthday?'),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _DateBox(controller: _day, hint: 'DD', min: 1, max: 31, start: 1, onChanged: _dateChanged),
                const SizedBox(width: 15),
                _DateBox(controller: _month, hint: 'MM', min: 1, max: 12, start: 1, onChanged: _dateChanged),
                const SizedBox(width: 15),
                _DateBox(
                  controller: _year,
                  hint: 'YYYY',
                  min: 1900,
                  max: ref.read(clockProvider)().year,
                  start: 2000,
                  width: 110,
                  onChanged: _dateChanged,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Type it in, or drag a box up and down.', style: wmText(15, Colors.white70)),
          ],
        );

      case _Step.email:
        return Column(
          children: [
            ask('What is your email?'),
            _InputPill(
              controller: _email,
              hint: 'Write your email here...',
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              onChanged: () => setState(() => _error = null),
              onSubmitted: _continue,
            ),
          ],
        );

      case _Step.password:
        return AutofillGroup(
          child: Column(
            children: [
              ask('Create a password'),
              _InputPill(
                controller: _password,
                hint: 'Enter your password...',
                obscure: _hidePassword,
                autofillHints: const [AutofillHints.newPassword],
                onToggleObscure: () => setState(() => _hidePassword = !_hidePassword),
                onChanged: () => setState(() => _error = null),
              ),
              const SizedBox(height: 20),
              ask('Confirm password'),
              _InputPill(
                controller: _confirm,
                hint: 'Confirm your password...',
                obscure: _hideConfirm,
                autofillHints: const [AutofillHints.newPassword],
                onToggleObscure: () => setState(() => _hideConfirm = !_hideConfirm),
                onChanged: () => setState(() => _error = null),
                onSubmitted: _continue,
              ),
              const SizedBox(height: 10),
              Text(
                'At least ${OnboardingScreen.minPasswordLength} characters.',
                style: wmText(15, Colors.white70),
              ),
            ],
          ),
        );

      case _Step.axo:
        return Column(
          children: [
            ask('What color would be best for your axo?'),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 15,
              runSpacing: 15,
              children: [
                for (final morph in AxoMorph.starters)
                  _AxoChoice(
                    morph: morph,
                    selected: _morph == morph,
                    onTap: () => setState(() => _morph = morph),
                  ),
              ],
            ),
          ],
        );

      case _Step.axoName:
        final morph = _morph ?? AxoMorph.mist;
        return Column(
          children: [
            ask("What is your axo's name?"),
            LivingAxo(morph: morph, height: 140, floating: true, semanticLabel: 'Your ${morph.label} axolotl'),
            const SizedBox(height: 20),
            _InputPill(
              controller: _petName,
              hint: 'Name your axo...',
              capitalization: TextCapitalization.words,
              maxLength: UserProfile.maxPetNameLength,
              onChanged: () => setState(() {}),
              onSubmitted: _continue,
            ),
          ],
        );
    }
  }

  void _dateChanged() => setState(() => _error = null);
}

// ---------------- Pieces ----------------

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${(value * _Step.values.length).round() + 1} of ${_Step.values.length}',
      excludeSemantics: true,
      child: Container(
        width: 300,
        height: 10,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: 300 * value,
          height: 10,
          decoration: BoxDecoration(color: signUpProgressBlue, borderRadius: BorderRadius.circular(20)),
        ),
      ),
    );
  }
}

/// A white box with gradient text, for one answer.
class _InputPill extends StatelessWidget {
  const _InputPill({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.keyboardType,
    this.capitalization = TextCapitalization.none,
    this.autofillHints,
    this.maxLength,
    this.obscure,
    this.onToggleObscure,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;
  final VoidCallback? onSubmitted;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final Iterable<String>? autofillHints;
  final int? maxLength;
  final bool? obscure;
  final VoidCallback? onToggleObscure;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: AppTheme.font,
      fontSize: 22,
      fontWeight: FontWeight.w800,
      foreground: Paint()..shader = inputTextGradient.createShader(const Rect.fromLTWH(0, 0, 260, 40)),
    );
    return Container(
      width: 300,
      height: 60,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboardType,
        textCapitalization: capitalization,
        autofillHints: autofillHints,
        autocorrect: obscure == null && keyboardType != TextInputType.emailAddress,
        obscureText: obscure ?? false,
        textAlign: TextAlign.center,
        textAlignVertical: TextAlignVertical.center,
        inputFormatters: maxLength == null ? null : [LengthLimitingTextInputFormatter(maxLength)],
        style: style,
        cursorColor: const Color(0xFFA0D1FF),
        onChanged: (_) => onChanged(),
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hint,
          hintStyle: wmText(20, const Color(0xFFB9DDFF)),
          contentPadding: EdgeInsets.symmetric(horizontal: onToggleObscure == null ? 12 : 48),
          suffixIcon: onToggleObscure == null
              ? null
              : IconButton(
                  tooltip: obscure! ? 'Show password' : 'Hide password',
                  icon: Icon(obscure! ? Icons.visibility_off : Icons.visibility, color: const Color(0xFFA0D1FF)),
                  onPressed: onToggleObscure,
                ),
        ),
      ),
    );
  }
}

class _GenderOption extends StatelessWidget {
  const _GenderOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.textColor,
    this.textGradient,
    this.selectedColor,
    this.selectedGradient,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? textColor;
  final Gradient? textGradient;
  final Color? selectedColor;
  final Gradient? selectedGradient;

  @override
  Widget build(BuildContext context) {
    final style = wmText(24, Colors.white, bold: true);
    final Widget text = selected
        ? Text(label, style: style)
        : textGradient != null
        ? GradientText(label, style: style, gradient: textGradient!)
        : Text(label, style: style.copyWith(color: textColor));
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 300,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? (selectedGradient == null ? selectedColor : null) : Colors.white,
            gradient: selected ? selectedGradient : null,
            borderRadius: BorderRadius.circular(20),
          ),
          child: text,
        ),
      ),
    );
  }
}

/// One part of the birthday: type it, or drag up and down to change it.
class _DateBox extends StatefulWidget {
  const _DateBox({
    required this.controller,
    required this.hint,
    required this.min,
    required this.max,
    required this.start,
    required this.onChanged,
    this.width = 90,
  });

  final TextEditingController controller;
  final String hint;
  final int min;
  final int max;

  /// Where dragging starts from when the box is empty.
  final int start;
  final VoidCallback onChanged;
  final double width;

  @override
  State<_DateBox> createState() => _DateBoxState();
}

class _DateBoxState extends State<_DateBox> {
  double _dragged = 0;

  void _step(int by) {
    final current = int.tryParse(widget.controller.text) ?? widget.start - by;
    final next = (current + by).clamp(widget.min, widget.max);
    widget.controller.text = '$next';
    Buzz.select();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: AppTheme.font,
      fontSize: 22,
      fontWeight: FontWeight.w800,
      foreground: Paint()..shader = inputTextGradient.createShader(const Rect.fromLTWH(0, 0, 90, 40)),
    );
    return Semantics(
      label: switch (widget.hint) {
        'DD' => 'Day',
        'MM' => 'Month',
        _ => 'Year',
      },
      value: widget.controller.text,
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: GestureDetector(
        onVerticalDragStart: (_) => _dragged = 0,
        onVerticalDragUpdate: (d) {
          _dragged += d.delta.dy;
          // Every 14 points of drag is one step; up counts up.
          while (_dragged.abs() >= 14) {
            final up = _dragged < 0;
            _dragged += up ? 14 : -14;
            _step(up ? 1 : -1);
          }
        },
        dragStartBehavior: DragStartBehavior.down,
        child: Container(
          width: widget.width,
          height: 60,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Stack(
            children: [
              Center(
                child: SizedBox(
                  width: widget.width - 30,
                  child: TextField(
                    controller: widget.controller,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: style,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(widget.hint.length),
                    ],
                    onChanged: (_) => widget.onChanged(),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      hintText: widget.hint,
                      hintStyle: wmText(20, const Color(0xFFB9DDFF)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: widget.hint == 'YYYY' ? 3 : 8,
                top: 0,
                bottom: 0,
                child: Center(child: Image.asset('images/arrow3.png', width: 16, height: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An axolotl to pick. The chosen one grows and does a happy hop.
class _AxoChoice extends StatefulWidget {
  const _AxoChoice({required this.morph, required this.selected, required this.onTap});

  final AxoMorph morph;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_AxoChoice> createState() => _AxoChoiceState();
}

class _AxoChoiceState extends State<_AxoChoice> {
  final _axo = GlobalKey<LivingAxoState>();

  @override
  void didUpdateWidget(_AxoChoice old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _axo.currentState?.celebrate();
  }

  @override
  Widget build(BuildContext context) {
    const base = 96.0;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${widget.morph.label} axolotl',
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: widget.selected ? 1.25 : 1,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: IgnorePointer(
              child: LivingAxo(key: _axo, morph: widget.morph, height: base, bubbles: false),
            ),
          ),
        ),
      ),
    );
  }
}

class _TermsLine extends StatefulWidget {
  const _TermsLine();

  @override
  State<_TermsLine> createState() => _TermsLineState();
}

class _TermsLineState extends State<_TermsLine> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => launchUrl(AppConfig.termsUrl, mode: LaunchMode.externalApplication);
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => launchUrl(AppConfig.privacyPolicyUrl, mode: LaunchMode.externalApplication);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = wmText(14, Colors.white);
    final link = style.copyWith(decoration: TextDecoration.underline, decorationColor: Colors.white);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 14),
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            const TextSpan(text: 'By finishing you agree to the '),
            TextSpan(text: 'Terms', style: link, recognizer: _terms),
            const TextSpan(text: ' and '),
            TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
            const TextSpan(text: '.'),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
