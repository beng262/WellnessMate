import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/comfort_settings.dart';
import 'core/theme/look_settings.dart';
import 'features/room/room_view.dart';

/// The most the phone's text size setting enlarges the app's text.
const maxTextScale = 1.3;

class WellnessMateApp extends ConsumerWidget {
  const WellnessMateApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorTheme = ref.watch(lookSettingsProvider.select((l) => l.theme));
    final calm = ref.watch(comfortProvider.select((c) => c.calmMotion));
    // The furniture's pictures start loading with the app, so they're
    // there by the time the room is.
    ref.listen(furnitureSpritesProvider, (_, _) {});
    return MaterialApp.router(
      title: 'WellnessMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(colorTheme),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        // The phone's text size is followed up to maxTextScale: every screen
        // is laid out to hold that much, and past it words start to be cut
        // off.
        final sized = MediaQuery.withClampedTextScaling(maxScaleFactor: maxTextScale, child: child!);
        // Calm motion holds everything still, the same way the phone's own
        // Reduce Motion does: every animation checks this flag.
        return calm ? MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: sized) : sized;
      },
    );
  }
}
