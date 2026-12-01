import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The six colour themes from the Theme page. Ocean Blue is the original
/// WellnessMate look; the others recolour the same shades.
enum AppColorTheme {
  oceanBlue('Ocean Blue', Color(0xFF63B4FF), Color(0xFFCAE1FF)),
  sunsetPink('Sunset Pink', Color(0xFFFF9AF5), Color(0xFFFFE1F5)),
  lavenderPurple('Lavender Purple', Color(0xFFB4A8FA), Color(0xFFE8E5FF)),
  forestGreen('Forest Green', Color(0xFF4CAF50), Color(0xFFC8E6C9)),
  sunsetOrange('Sunset Orange', Color(0xFFFF7043), Color(0xFFFFCCBC)),
  midnightBlue('Midnight Blue', Color(0xFF3F51B5), Color(0xFFC5CAE9));

  const AppColorTheme(this.label, this.primary, this.secondary);

  final String label;
  final Color primary;
  final Color secondary;

  static AppColorTheme fromStored(String? name) =>
      values.firstWhere((t) => t.name == name, orElse: () => AppColorTheme.oceanBlue);
}

/// Every colour the screens use, named by what it does in the original design.
/// Read it with `context.wm`.
@immutable
class WmPalette extends ThemeExtension<WmPalette> {
  const WmPalette({
    required this.deep,
    required this.bar,
    required this.ink,
    required this.base,
    required this.sky,
    required this.text,
    required this.soft,
    required this.pale,
    required this.mist,
    required this.light,
    required this.panel,
    required this.track,
    required this.foam,
    required this.glint,
    required this.hueShift,
    this.shift,
  });

  /// Selected day, profile titles, the progress fill.
  final Color deep;

  /// The bottom bar, weekday labels.
  final Color bar;

  /// Dates and numbers.
  final Color ink;

  /// The drawer and full-colour pages.
  final Color base;

  /// The lower end of page gradients.
  final Color sky;

  /// Goal titles on white.
  final Color text;

  /// Rows in the drawer.
  final Color soft;

  /// Small labels on light backgrounds.
  final Color pale;

  /// Things that are switched off.
  final Color mist;

  /// The upper end of page gradients, soft buttons.
  final Color light;

  /// The diary's side panel.
  final Color panel;

  /// The progress card.
  final Color track;

  /// The strip under the progress bar.
  final Color foam;

  /// The shine on the progress fill.
  final Color glint;

  /// How far this theme's hue is from Ocean Blue's, in degrees.
  final double hueShift;

  /// Turns an Ocean Blue colour into this theme's. Null for Ocean Blue.
  final ColorShift? shift;

  /// Any colour from the Ocean Blue design (the room, the furniture...)
  /// recoloured for this theme.
  Color tint(Color oceanColor) => shift?.apply(oceanColor) ?? oceanColor;

  static const ocean = WmPalette(
    deep: Color(0xFF0083FF),
    bar: Color(0xFF3DA0FF),
    ink: Color(0xFF399FFF),
    base: Color(0xFF63B4FF),
    sky: Color(0xFF69B7FF),
    text: Color(0xFF74BCFF),
    soft: Color(0xFF9ACCFF),
    pale: Color(0xFFA0D1FF),
    mist: Color(0xFFB9DDFF),
    light: Color(0xFFCAE1FF),
    panel: Color(0xFFD2E8FD),
    track: Color(0xFFD9EDFF),
    foam: Color(0xFFF0F8FF),
    glint: Color(0xFF90C9FF),
    hueShift: 0,
  );

  /// Builds a theme's shades from the Ocean Blue ones: same lightness steps,
  /// the theme's hue and saturation, darker or lighter to match its primary.
  factory WmPalette.of(AppColorTheme theme) {
    if (theme == AppColorTheme.oceanBlue) return ocean;
    final from = HSLColor.fromColor(ocean.base);
    final to = HSLColor.fromColor(theme.primary);
    final shift = ColorShift._(
      hue: to.hue,
      saturationScale: to.saturation / from.saturation,
      lightnessOffset: (to.lightness - from.lightness).clamp(-0.25, 0.05),
      fromLightness: from.lightness,
    );

    var hueShift = to.hue - from.hue;
    if (hueShift > 180) hueShift -= 360;
    if (hueShift < -180) hueShift += 360;

    return WmPalette(
      deep: shift.apply(ocean.deep),
      bar: shift.apply(ocean.bar),
      ink: shift.apply(ocean.ink),
      base: theme.primary,
      sky: shift.apply(ocean.sky),
      text: shift.apply(ocean.text),
      soft: shift.apply(ocean.soft),
      pale: shift.apply(ocean.pale),
      mist: shift.apply(ocean.mist),
      light: theme.secondary,
      panel: shift.apply(ocean.panel),
      track: shift.apply(ocean.track),
      foam: shift.apply(ocean.foam),
      glint: shift.apply(ocean.glint),
      hueShift: hueShift,
      shift: shift,
    );
  }

  /// The soft gradient behind most pages.
  LinearGradient get pageGradient => LinearGradient(
    colors: [light, sky],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  @override
  WmPalette copyWith() => this;

  @override
  WmPalette lerp(WmPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return WmPalette(
      deep: l(deep, other.deep),
      bar: l(bar, other.bar),
      ink: l(ink, other.ink),
      base: l(base, other.base),
      sky: l(sky, other.sky),
      text: l(text, other.text),
      soft: l(soft, other.soft),
      pale: l(pale, other.pale),
      mist: l(mist, other.mist),
      light: l(light, other.light),
      panel: l(panel, other.panel),
      track: l(track, other.track),
      foam: l(foam, other.foam),
      glint: l(glint, other.glint),
      hueShift: hueShift + (other.hueShift - hueShift) * t,
      shift: t < 0.5 ? shift : other.shift,
    );
  }
}

/// Moves a colour from Ocean Blue to another theme: the theme's hue and
/// saturation, darker or lighter to match its main colour. Remembers what it
/// has worked out, since the room asks for the same colours every frame.
class ColorShift {
  ColorShift._({
    required this.hue,
    required this.saturationScale,
    required this.lightnessOffset,
    required this.fromLightness,
  });

  final double hue;
  final double saturationScale;
  final double lightnessOffset;
  final double fromLightness;
  final _cache = <int, Color>{};

  Color apply(Color c) => _cache.putIfAbsent(c.toARGB32(), () {
    final hsl = HSLColor.fromColor(c);
    // Pale shades stay pale: the offset fades out towards white.
    final weight = ((1 - hsl.lightness) / (1 - fromLightness)).clamp(0.0, 1.2);
    return hsl
        .withHue(hue)
        .withSaturation((hsl.saturation * saturationScale).clamp(0.0, 1.0))
        .withLightness((hsl.lightness + lightnessOffset * weight).clamp(0.0, 1.0))
        .toColor();
  });
}

/// The welcome and sign-up gradient: blue, pink, purple. The same in every theme.
const skyGradient = LinearGradient(
  colors: [Color(0xFF69B7FF), Color(0xFFFF9AF5), Color(0xFFB4A8FA)],
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
);

/// The same three colours left to right, for text on white buttons.
const skyTextGradient = LinearGradient(
  colors: [Color(0xFF69B7FF), Color(0xFFFF9AF5), Color(0xFFB4A8FA)],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

/// Pink, blue, lilac: what you type in the sign-up boxes.
const inputTextGradient = LinearGradient(
  colors: [Color(0xFFFF9AF5), Color(0xFFA0D1FF), Color(0xFFCFB5FA)],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

/// The blue the sign-up progress bar fills with.
const signUpProgressBlue = Color(0xFF4C7EFF);

extension WmPaletteContext on BuildContext {
  WmPalette get wm => Theme.of(this).extension<WmPalette>() ?? WmPalette.ocean;
}

/// A colour matrix for the room picture: brightness, contrast, saturation and
/// a hue turn in degrees, applied in that order.
List<double> lookMatrix({
  double brightness = 1,
  double contrast = 1,
  double saturation = 1,
  double hue = 0,
}) {
  // 4x5 matrices multiplied as 5x5 with an implied last row of 0 0 0 0 1.
  List<double> multiply(List<double> a, List<double> b) {
    final out = List<double>.filled(20, 0);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 5; col++) {
        var sum = col == 4 ? a[row * 5 + 4] : 0.0;
        for (var k = 0; k < 4; k++) {
          sum += a[row * 5 + k] * b[k * 5 + col];
        }
        out[row * 5 + col] = sum;
      }
    }
    return out;
  }

  final b = brightness;
  final brightnessM = <double>[b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0];

  final c = contrast;
  final t = 128 * (1 - c);
  final contrastM = <double>[c, 0, 0, 0, t, 0, c, 0, 0, t, 0, 0, c, 0, t, 0, 0, 0, 1, 0];

  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final s = saturation;
  final saturationM = <double>[
    lr * (1 - s) + s, lg * (1 - s), lb * (1 - s), 0, 0, //
    lr * (1 - s), lg * (1 - s) + s, lb * (1 - s), 0, 0, //
    lr * (1 - s), lg * (1 - s), lb * (1 - s) + s, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  final a = hue * math.pi / 180;
  final cosA = math.cos(a), sinA = math.sin(a);
  final hueM = <double>[
    lr + cosA * (1 - lr) + sinA * -lr, lg + cosA * -lg + sinA * -lg, lb + cosA * -lb + sinA * (1 - lb), 0, 0, //
    lr + cosA * -lr + sinA * 0.143, lg + cosA * (1 - lg) + sinA * 0.140, lb + cosA * -lb + sinA * -0.283, 0, 0, //
    lr + cosA * -lr + sinA * -(1 - lr), lg + cosA * -lg + sinA * lg, lb + cosA * (1 - lb) + sinA * lb, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  return multiply(hueM, multiply(saturationM, multiply(contrastM, brightnessM)));
}
