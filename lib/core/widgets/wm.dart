import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/wm_palette.dart';

/// Shared pieces of the original WellnessMate design.

/// Text in Nunito. Big bold text (18 and up) is a heading, so it's set in
/// Fredoka instead, which keeps every screen's titles matching.
TextStyle wmText(double size, Color color, {bool bold = false, TextDecoration? decoration}) {
  if (bold && size >= 18) return wmTitle(size, color, decoration: decoration);
  return TextStyle(
    fontFamily: AppTheme.font,
    fontSize: size,
    color: color,
    fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
    decoration: decoration,
    decorationColor: color,
  );
}

/// A heading in Fredoka.
TextStyle wmTitle(double size, Color color, {FontWeight weight = FontWeight.w600, TextDecoration? decoration}) =>
    TextStyle(
      fontFamily: AppTheme.headingFont,
      fontFamilyFallback: AppTheme.headingFallback,
      fontSize: size,
      color: color,
      fontWeight: weight,
      decoration: decoration,
      decorationColor: color,
    );

/// Text painted with a gradient.
class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, required this.style, this.gradient = skyTextGradient, this.textAlign});

  final String text;
  final TextStyle style;
  final Gradient gradient;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: gradient.createShader,
      child: Text(
        text,
        style: style.copyWith(color: Colors.white),
        textAlign: textAlign,
      ),
    );
  }
}

/// The white rounded button with blue-pink-purple text.
class WhiteButton extends StatelessWidget {
  const WhiteButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.width = 250,
    this.height = 50,
    this.radius = 25,
    this.fontSize = 18,
    this.busy = false,
    this.shadow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final double width;
  final double height;
  final double radius;
  final double fontSize;
  final bool busy;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onPressed == null ? 0.7 : 1,
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: shadow
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 5))]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(radius),
              onTap: enabled ? onPressed : null,
              child: Center(
                child: busy
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF69B7FF)),
                      )
                    : GradientText(label, style: wmText(fontSize, Colors.white, bold: true)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the original icon images as a button, with a finger-sized target.
class ImageButton extends StatelessWidget {
  const ImageButton({
    super.key,
    required this.asset,
    required this.label,
    required this.onPressed,
    this.width = 24,
    this.height,
    this.color,
  });

  final String asset;
  final String label;
  final VoidCallback? onPressed;
  final double width;
  final double? height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onPressed,
          radius: 26,
          // At least 44 points square, so it's easy to hit.
          child: SizedBox(
            width: math.max(44, width),
            height: math.max(44, height ?? width),
            child: Center(
              child: Image.asset(asset, width: width, height: height ?? width, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white back arrow.
class BackArrowButton extends StatelessWidget {
  const BackArrowButton({super.key, required this.onPressed, this.size = 20, this.color});

  final VoidCallback onPressed;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ImageButton(asset: 'images/BackArrow.png', label: 'Back', width: size, color: color, onPressed: onPressed);
  }
}

/// The light gradient behind the calendar, profile and new goal pages.
/// Fills the screen.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: context.wm.pageGradient),
      child: SizedBox.expand(child: child),
    );
  }
}

/// The blue, pink and purple gradient behind welcome and sign-up. Fills the
/// screen.
class SkyBackground extends StatelessWidget {
  const SkyBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: skyGradient),
      child: SizedBox.expand(child: child),
    );
  }
}

/// A plain white rounded box, the building block of every screen.
class WhiteBox extends StatelessWidget {
  const WhiteBox({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.radius = 20,
    this.padding,
    this.shadow = false,
  });

  final Widget child;
  final double? width;
  final double? height;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 5, offset: const Offset(0, 2))]
            : null,
      ),
      child: child,
    );
  }
}
