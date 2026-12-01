import 'package:material_ui/material_ui.dart';

import '../axo/axo_morph.dart';
import '../axo/living_axo.dart';
import 'wm.dart';

/// Shown for the moment it takes to learn whether someone is signed in.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SkyBackground(
        child: Center(child: LivingAxo(morph: AxoMorph.mist, height: 150, floating: true, bubbles: false)),
      ),
    );
  }
}
