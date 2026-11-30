import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'axo_avatar.dart';

/// Shown for the moment it takes to learn whether someone is signed in.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pond.water,
      body: const Center(child: FloatingAxo(morph: AxoMorph.mist, height: 150)),
    );
  }
}
