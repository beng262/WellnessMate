import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import 'auth_repository.dart';

const _fieldBlue = Color(0xFF69B7FF);

/// "Welcome Back!": email, password, and a way back in if you forgot it.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      showMessage(context, 'Please fill in your email and password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).signIn(email: _email.text, password: _password.text);
      // The router moves on to the home screen once the sign-in lands.
    } on AuthFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      showMessage(context, 'Type your email above first, then tap "Forgot password?" again.');
      return;
    }
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) showMessage(context, 'If $email has an account, a reset link is on its way.');
    } on AuthFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final input = wmText(18, _fieldBlue);
    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(30),
                child: AutofillGroup(
                  child: Column(
                    children: [
                      const SizedBox(height: 60),
                      Semantics(
                        header: true,
                        child: Text('Welcome Back!', style: wmText(32, Colors.white, bold: true)),
                      ),
                      const SizedBox(height: 10),
                      Text('Sign in to continue', style: wmText(18, Colors.white)),
                      const SizedBox(height: 60),
                      _Field(
                        child: TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          autocorrect: false,
                          style: input,
                          textAlignVertical: TextAlignVertical.center,
                          decoration: const InputDecoration(
                            hintText: 'Email',
                            hintStyle: TextStyle(color: Colors.grey),
                            border: InputBorder.none,
                            icon: Icon(Icons.email, color: _fieldBlue),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _Field(
                        child: TextField(
                          controller: _password,
                          obscureText: _hidePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _signIn(),
                          style: input,
                          textAlignVertical: TextAlignVertical.center,
                          decoration: InputDecoration(
                            hintText: 'Password',
                            hintStyle: const TextStyle(color: Colors.grey),
                            border: InputBorder.none,
                            icon: const Icon(Icons.lock, color: _fieldBlue),
                            suffixIcon: IconButton(
                              tooltip: _hidePassword ? 'Show password' : 'Hide password',
                              icon: Icon(
                                _hidePassword ? Icons.visibility : Icons.visibility_off,
                                color: _fieldBlue,
                              ),
                              onPressed: () => setState(() => _hidePassword = !_hidePassword),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _forgotPassword,
                          child: Text(
                            'Forgot password?',
                            style: wmText(
                              14,
                              Colors.white,
                              decoration: TextDecoration.underline,
                            ).copyWith(decorationThickness: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      WhiteButton(
                        label: 'Login',
                        width: double.infinity,
                        busy: _busy,
                        onPressed: _signIn,
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => context.pushReplacement(Routes.onboarding),
                        child: Text(
                          "Don't have an account? Sign up",
                          style: wmText(
                            16,
                            Colors.white,
                            decoration: TextDecoration.underline,
                          ).copyWith(decorationThickness: 2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 8,
                child: BackArrowButton(
                  onPressed: () => context.canPop() ? context.pop() : context.go(Routes.welcome),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      alignment: Alignment.center,
      child: child,
    );
  }
}
