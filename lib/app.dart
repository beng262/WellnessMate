import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/look_settings.dart';

class WellnessMateApp extends ConsumerWidget {
  const WellnessMateApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorTheme = ref.watch(lookSettingsProvider.select((l) => l.theme));
    return MaterialApp.router(
      title: 'WellnessMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(colorTheme),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
