import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/axo/axo_painter.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/svg_path.dart';

/// The jellyfish who lives with your axolotl. It bobs and pulses, its
/// tentacles drift, and it does a happy flip when tapped.
class JellyBuddy extends StatefulWidget {
  const JellyBuddy({super.key, required this.scale});

  /// Room units to points; the jellyfish is 40 by 44 units.
  final double scale;

  static const size = Size(40, 44);

  @override
  State<JellyBuddy> createState() => _JellyBuddyState();
}

class _JellyBuddyState extends State<JellyBuddy> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<double>(0);
  final _rng = math.Random();
  double _t = 0;
  double _flipStart = -10;
  double _nextBlink = 2;
  double _blinkStart = -10;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    _t = elapsed.inMicroseconds / 1e6;
    if (_t > _nextBlink) {
      _blinkStart = _t;
      _nextBlink = _t + 2.5 + _rng.nextDouble() * 3.5;
    }
    _frame.value = _t;
  }

  void _flip() {
    if (_still) return;
    if (_t - _flipStart > 0.9) _flipStart = _t;
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.scale;
    return Semantics(
      label: 'Jellyfish friend',
      button: true,
      onTap: _flip,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _flip,
        child: RepaintBoundary(
          child: CustomPaint(
            size: JellyBuddy.size * k,
            painter: _JellyPainter(this, k, context.wm),
          ),
        ),
      ),
    );
  }
}

class _JellyPainter extends CustomPainter {
  _JellyPainter(this.state, this.scale, this.wm) : super(repaint: state._frame);

  final _JellyBuddyState state;
  final double scale;

  /// The jellyfish is drawn in Ocean Blue and recoloured for the theme.
  final WmPalette wm;

  static final _bell = svgPath(
    'M34.515 20.269C34.522 20.659 34.466 21.053 34.294 21.403C32.586 24.871 27.019 24.871 20 24.871C12.944 24.871 7.471 25.266 5.694 21.399C5.533 21.05 5.477 20.662 5.484 20.277C5.593 14.382 7.471 4 20 4C32.522 4 34.404 14.373 34.515 20.269Z',
  );

  @override
  void paint(Canvas canvas, Size size) {
    final t = state._t;
    final still = state._still;
    final flip = (t - state._flipStart) / 0.85;
    final flipping = flip >= 0 && flip <= 1;
    final pulse = still ? 0.0 : math.sin(2 * math.pi * t / 2.6);
    final bob = still ? 0.0 : -2.2 * pulse;
    final hop = flipping ? -12 * math.sin(math.pi * flip) : 0.0;
    final b = (t - state._blinkStart) / 0.14;
    final blink = b >= 0 && b <= 1 ? math.sin(math.pi * b) : 0.0;

    canvas.save();
    canvas.scale(scale);
    canvas.translate(0, bob + hop);
    if (flipping) {
      canvas.translate(20, 16);
      canvas.rotate(2 * math.pi * Curves.easeInOut.transform(flip));
      canvas.translate(-20, -16);
    }

    const skin = Color(0xFFF2F9FF);
    final tentacle = Paint()
      ..color = skin
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    void arm(Offset root, Offset tip, int i) {
      final sway = still ? 0.0 : math.sin(t * 2.6 + i * 1.1) * 2.2;
      final mid = Offset((root.dx + tip.dx) / 2 + sway, (root.dy + tip.dy) / 2);
      canvas.drawPath(
        Path()
          ..moveTo(root.dx, root.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, tip.dx + sway * 0.6, tip.dy - pulse * 1.2),
        tentacle,
      );
    }

    arm(const Offset(13.3, 23.4), const Offset(4.8, 31.4), 0);
    arm(const Offset(26.4, 23), const Offset(35.2, 31), 1);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(20, 20.3), width: 29, height: 13.2),
      Paint()..color = wm.tint(const Color(0xFFB8DEFF)),
    );
    arm(const Offset(15, 25.8), const Offset(10.8, 37.4), 2);
    arm(const Offset(25, 25.7), const Offset(29, 37.2), 3);

    // The bell squeezes as it rises.
    canvas.save();
    canvas.translate(20, 24);
    canvas.scale(1 + 0.05 * pulse, 1 - 0.05 * pulse);
    canvas.translate(-20, -24);
    canvas.drawPath(_bell, Paint()..color = wm.tint(const Color(0xFF37A3FF)).withValues(alpha: 0.4));
    canvas.restore();

    canvas.drawRRect(RRect.fromLTRBR(10.6, 9.2, 29.4, 25.6, const Radius.circular(8.4)), Paint()..color = skin);
    canvas.drawCircle(const Offset(13.2, 21), 1.7, Paint()..color = const Color(0x66FF9DB5));
    canvas.drawCircle(const Offset(26.8, 21), 1.7, Paint()..color = const Color(0x66FF9DB5));

    final eyeColor = wm.tint(const Color(0xFF003F74));
    final happy = flipping;
    for (final x in const [15.54, 24.59]) {
      if (happy) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(x, 18.2), radius: 2.1),
          math.pi * 1.1,
          math.pi * 0.8,
          false,
          Paint()
            ..color = eyeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1
            ..strokeCap = StrokeCap.round,
        );
        continue;
      }
      canvas.save();
      canvas.translate(x, 17.58);
      canvas.scale(1, 1 - 0.85 * blink);
      canvas.drawCircle(Offset.zero, 2.514, Paint()..color = eyeColor);
      canvas.drawCircle(const Offset(-0.5, -0.5), 1.0, Paint()..color = Colors.white);
      canvas.drawCircle(const Offset(0.6, 1.0), 0.5, Paint()..color = Colors.white);
      canvas.restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo(19.06, 19.84)
        ..quadraticBezierTo(20.06, 20.75, 21.07, 19.84),
      Paint()
        ..color = wm.tint(const Color(0xFF004C8D))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..strokeCap = StrokeCap.round,
    );
    for (final (c, rx, ry, deg) in const [
      (Offset(13.98, 7.07), 2.67, 1.34, -15.3),
      (Offset(25.97, 7.93), 1.66, 0.78, 18.0),
    ]) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(deg * math.pi / 180);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      );
      canvas.restore();
    }
    canvas.restore();

    if (flipping) {
      canvas.save();
      canvas.scale(scale);
      final u = flip;
      canvas.drawPath(
        heartPath(Offset(30 + 6 * u, 4 - 14 * u), 3.2),
        Paint()..color = const Color(0xFFFF8FB8).withValues(alpha: 1 - u),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_JellyPainter old) => old.scale != scale || old.wm != wm;
}
