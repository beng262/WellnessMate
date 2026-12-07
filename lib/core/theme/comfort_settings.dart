import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Ways to make the app gentler, for anyone who finds movement, buzzing,
/// streaks or a busy screen too much: often people with ADHD, autism or
/// both. Saved on the device; every one is off until it's turned on, apart
/// from buzzes.
class ComfortSettings {
  const ComfortSettings({
    this.calmMotion = false,
    this.buzzes = true,
    this.hideStreaks = false,
    this.oneAtATime = false,
    this.quietAxo = false,
  });

  /// Everything holds still, as with the phone's Reduce Motion: no bobbing,
  /// no fish or bubbles, no sparkles.
  final bool calmMotion;

  /// Little taps of vibration when something happens.
  final bool buzzes;

  /// No streak counts anywhere, so a missed day never feels like a loss.
  final bool hideStreaks;

  /// Home shows the next goal only, not the whole list.
  final bool oneAtATime;

  /// The axolotl speaks only when you do something, never on its own.
  final bool quietAxo;

  ComfortSettings copyWith({bool? calmMotion, bool? buzzes, bool? hideStreaks, bool? oneAtATime, bool? quietAxo}) {
    return ComfortSettings(
      calmMotion: calmMotion ?? this.calmMotion,
      buzzes: buzzes ?? this.buzzes,
      hideStreaks: hideStreaks ?? this.hideStreaks,
      oneAtATime: oneAtATime ?? this.oneAtATime,
      quietAxo: quietAxo ?? this.quietAxo,
    );
  }
}

final comfortProvider = NotifierProvider<ComfortController, ComfortSettings>(ComfortController.new);

class ComfortController extends Notifier<ComfortSettings> {
  static const _prefix = 'comfort.';

  @override
  ComfortSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    bool read(String key, bool fallback) => prefs.getBool('$_prefix$key') ?? fallback;
    final settings = ComfortSettings(
      calmMotion: read('calmMotion', false),
      buzzes: read('buzzes', true),
      hideStreaks: read('hideStreaks', false),
      oneAtATime: read('oneAtATime', false),
      quietAxo: read('quietAxo', false),
    );
    Buzz.enabled = settings.buzzes;
    return settings;
  }

  void _save(String key, bool value, ComfortSettings next) {
    state = next;
    Buzz.enabled = next.buzzes;
    ref.read(sharedPreferencesProvider).setBool('$_prefix$key', value);
  }

  void setCalmMotion(bool v) => _save('calmMotion', v, state.copyWith(calmMotion: v));
  void setBuzzes(bool v) => _save('buzzes', v, state.copyWith(buzzes: v));
  void setHideStreaks(bool v) => _save('hideStreaks', v, state.copyWith(hideStreaks: v));
  void setOneAtATime(bool v) => _save('oneAtATime', v, state.copyWith(oneAtATime: v));
  void setQuietAxo(bool v) => _save('quietAxo', v, state.copyWith(quietAxo: v));
}

/// Taps of vibration that respect the Buzzes setting. Use these instead of
/// [HapticFeedback] directly.
abstract final class Buzz {
  static bool enabled = true;

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void select() {
    if (enabled) HapticFeedback.selectionClick();
  }
}
