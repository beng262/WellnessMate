import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'wm_palette.dart';

/// The colour theme and the room picture's adjustments from the Theme page.
/// Saved on the device.
class LookSettings {
  const LookSettings({
    this.theme = AppColorTheme.oceanBlue,
    this.brightness = 1,
    this.contrast = 1,
    this.saturation = 1,
    this.hue = 0,
    this.blur = 0,
  });

  final AppColorTheme theme;
  final double brightness;
  final double contrast;
  final double saturation;
  final double hue;
  final double blur;

  LookSettings copyWith({
    AppColorTheme? theme,
    double? brightness,
    double? contrast,
    double? saturation,
    double? hue,
    double? blur,
  }) {
    return LookSettings(
      theme: theme ?? this.theme,
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      hue: hue ?? this.hue,
      blur: blur ?? this.blur,
    );
  }
}

final lookSettingsProvider = NotifierProvider<LookSettingsController, LookSettings>(LookSettingsController.new);

class LookSettingsController extends Notifier<LookSettings> {
  static const _prefix = 'look.';

  @override
  LookSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    double read(String key, double fallback) => prefs.getDouble('$_prefix$key') ?? fallback;
    return LookSettings(
      theme: AppColorTheme.fromStored(prefs.getString('${_prefix}theme')),
      brightness: read('brightness', 1),
      contrast: read('contrast', 1),
      saturation: read('saturation', 1),
      hue: read('hue', 0),
      blur: read('blur', 0),
    );
  }

  Future<void> setTheme(AppColorTheme theme) async {
    state = state.copyWith(theme: theme);
    await ref.read(sharedPreferencesProvider).setString('${_prefix}theme', theme.name);
  }

  Future<void> setBackground(LookSettings look) async {
    state = state.copyWith(
      brightness: look.brightness,
      contrast: look.contrast,
      saturation: look.saturation,
      hue: look.hue,
      blur: look.blur,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    await Future.wait([
      prefs.setDouble('${_prefix}brightness', look.brightness),
      prefs.setDouble('${_prefix}contrast', look.contrast),
      prefs.setDouble('${_prefix}saturation', look.saturation),
      prefs.setDouble('${_prefix}hue', look.hue),
      prefs.setDouble('${_prefix}blur', look.blur),
    ]);
  }
}
