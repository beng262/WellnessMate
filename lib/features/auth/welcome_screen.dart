import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/living_axo.dart';
import '../../core/widgets/wm.dart';

/// The first screen: three axolotls, "Welcome to the WellnessMate!", Get
/// Started, and a link for people who already have an account.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with TickerProviderStateMixin {
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  late final _fadeIn = CurvedAnimation(parent: _fade, curve: Curves.easeInOut);
  late final _slideIn = Tween<Offset>(
    begin: const Offset(0, 0.3),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _slide, curve: Curves.easeOutBack));

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _fade.forward();
      _slide.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _fade.value = 1;
      _slide.value = 1;
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Three axolotls stacked, smaller on short screens.
              final axoHeight = ((constraints.maxHeight - 330) / 3 - 20).clamp(70.0, 120.0);
              return Column(
                children: [
                  const Spacer(),
                  SlideTransition(
                    position: _slideIn,
                    child: FadeTransition(
                      opacity: _fadeIn,
                      child: Column(
                        children: [
                          for (final (i, (morph, outfit)) in const [
                            (AxoMorph.mist, AxoOutfit({AxoSlot.head: Accessory.sprout})),
                            (AxoMorph.blossom, AxoOutfit({AxoSlot.head: Accessory.bow})),
                            (AxoMorph.lilac, AxoOutfit({AxoSlot.head: Accessory.flowerCrown})),
                          ].indexed) ...[
                            if (i > 0) const SizedBox(height: 20),
                            LivingAxo(
                              morph: morph,
                              outfit: outfit,
                              height: axoHeight,
                              floating: true,
                              bubbles: false,
                              semanticLabel: i == 0 ? 'Three axolotls waving hello' : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  FadeTransition(
                    opacity: _fadeIn,
                    child: Semantics(
                      header: true,
                      child: Column(
                        children: [
                          Text('Welcome to the', style: wmText(28, Colors.white)),
                          const SizedBox(height: 5),
                          Text('WellnessMate!', style: wmText(32, Colors.white, bold: true)),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  FadeTransition(
                    opacity: _fadeIn,
                    child: WhiteButton(label: 'Get Started', onPressed: () => context.push(Routes.onboarding)),
                  ),
                  const SizedBox(height: 12),
                  FadeTransition(
                    opacity: _fadeIn,
                    child: TextButton(
                      onPressed: () => context.push(Routes.signIn),
                      child: Text(
                        'Have an account? Log in!',
                        style: wmText(16, Colors.white, decoration: TextDecoration.underline).copyWith(
                          decorationThickness: 2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
