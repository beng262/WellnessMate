import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'axo_geometry.dart';
import 'axo_morph.dart';
import 'axo_outfit.dart';

/// One frame of the axolotl's body language. Angles are in radians, lengths
/// in drawing units (the axolotl is 390 units tall).
class AxoPose {
  /// -1 (breathed out) to 1 (breathed in).
  double breath = 0;

  /// Head tilt; positive leans to the axolotl's left (screen right).
  double tilt = 0;

  /// How far down the head has drooped, for sleepy nods.
  double headDrop = 0;

  /// Where it's looking, from straight ahead.
  Offset gaze = Offset.zero;

  /// 0 = eyes open, 1 = shut.
  double lids = 0;

  /// Closed, smiling ^ ^ eyes.
  bool happyEyes = false;

  /// Mouth size: 1 is the drawing's open smile.
  double mouthX = 1;
  double mouthY = 1;

  /// Gill flutter: a phase that keeps running and how far they swing.
  double gillPhase = 0;
  double gillSwing = 0;

  /// Tail angle.
  double tail = 0;

  /// Arm raise; positive lifts the hand.
  double armLeft = 0;
  double armRight = 0;

  /// Squash and stretch about the feet, a lean, and how high it is off the
  /// ground.
  double squashX = 1;
  double squashY = 1;
  double lean = 0;
  double rise = 0;

  /// Seconds since it appeared, for twinkles.
  double time = 0;

  static final rest = AxoPose();
}

/// Draws the axolotl from [AxoGeometry] in any colour, wearing [outfit], in
/// [pose], filling [size] (the drawing's proportions are kept by height).
void paintAxo(
  Canvas canvas,
  Size size,
  AxoMorph morph,
  AxoOutfit outfit,
  AxoPose pose, {
  Color? shadow,
}) {
  final g = AxoGeometry.instance;
  final s = size.height / AxoGeometry.height;
  canvas.save();
  canvas.scale(s);
  canvas.translate(-AxoGeometry.left, -AxoGeometry.top);

  if (shadow != null) {
    final shrink = (1 - pose.rise / 160).clamp(0.55, 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(172, 441), width: 150 * shrink * pose.squashX, height: 20 * shrink),
      Paint()..color = shadow.withValues(alpha: shadow.a * shrink),
    );
  }

  final body = Paint()..color = morph.body;
  final gill = Paint()..color = morph.gill;

  // The whole axolotl: off the ground, leaning, squashed.
  canvas.translate(0, -pose.rise);
  _about(canvas, AxoGeometry.feet, rot: pose.lean, sx: pose.squashX, sy: pose.squashY);

  // Breathing swells the body from its base, so anything joined to it rides
  // up by exactly as much as the body's edge does at that height.
  final k = 0.016 * pose.breath;
  double lift(double y) => (AxoGeometry.bodyBase.dy - y) * k;

  // Tail, behind everything.
  canvas.save();
  _about(canvas, AxoGeometry.tailRoot, rot: pose.tail);
  canvas.drawPath(g.tail, gill);
  canvas.restore();

  // Arms, behind the body.
  final armStroke = Paint()
    ..color = morph.body
    ..style = PaintingStyle.stroke
    ..strokeWidth = AxoGeometry.armStrokeWidth
    ..strokeJoin = StrokeJoin.round;
  void arm(Offset shoulder, double rot, Path upper, List<Path> hand) {
    canvas.save();
    canvas.translate(0, -lift(shoulder.dy));
    _about(canvas, shoulder, rot: rot);
    canvas.drawPath(upper, armStroke);
    for (final p in hand) {
      canvas.drawPath(p, body);
    }
    canvas.restore();
  }

  arm(AxoGeometry.shoulderLeft, pose.armLeft, g.armLeftStroke, g.armLeftHand);
  arm(AxoGeometry.shoulderRight, -pose.armRight, g.armRightStroke, g.armRightHand);

  // Legs and feet.
  Paint leg((Offset, Offset, double) shade) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = AxoGeometry.armStrokeWidth
    ..strokeJoin = StrokeJoin.round
    ..shader = ui.Gradient.linear(shade.$1, shade.$2, [morph.body, morph.body, morph.shade], [0, shade.$3, 1]);
  canvas.drawPath(g.legLeftStroke, leg(AxoGeometry.legLeftShade));
  canvas.drawPath(g.legRightStroke, leg(AxoGeometry.legRightShade));
  for (final p in g.feetShapes) {
    canvas.drawPath(p, body);
  }

  // Body, with the shadow under the chin and the pale belly.
  canvas.save();
  _about(canvas, AxoGeometry.bodyBase, sx: 1 - 0.005 * pose.breath, sy: 1 + k);
  canvas.drawPath(g.body, body);
  final neck = AxoGeometry.neckShade;
  canvas.drawPath(
    g.body,
    Paint()
      ..shader = ui.Gradient.linear(
        neck.$1,
        neck.$2,
        [morph.shade.withValues(alpha: 0.6), morph.shade.withValues(alpha: 0)],
        [0, neck.$3],
      ),
  );
  canvas.drawPath(g.belly, Paint()..color = Colors.white.withValues(alpha: 0.4));
  _freckles(canvas, morph, AxoGeometry.frecklesBody, pose.time, 20);
  canvas.restore();

  // Neckwear sits on the body, tucked under the chin.
  final neckItem = outfit[AxoSlot.neck];
  if (neckItem != null) {
    canvas.save();
    canvas.translate(0, -lift(AxoGeometry.neck.dy));
    _about(canvas, AxoGeometry.neck, rot: pose.tilt * 0.3);
    _accessory(canvas, neckItem, pose);
    canvas.restore();
  }

  // The head, riding on the body.
  canvas.save();
  canvas.translate(0, -lift(AxoGeometry.bodyTop) + pose.headDrop);
  _about(canvas, AxoGeometry.neck, rot: pose.tilt);
  _gills(canvas, g, gill, pose);
  canvas.drawPath(g.head, body);
  _freckles(canvas, morph, AxoGeometry.frecklesHead, pose.time, 0);
  final cheek = Paint()..color = morph.cheek;
  canvas.drawPath(g.cheekLeft, cheek);
  canvas.drawPath(g.cheekRight, cheek);
  _eyes(canvas, g, morph, pose);

  canvas.save();
  _about(canvas, AxoGeometry.mouthCentre, sx: pose.mouthX, sy: pose.mouthY);
  canvas.drawPath(g.mouth, Paint()..color = const Color(0xFF16141C));
  canvas.drawPath(g.tongue, cheek);
  canvas.restore();

  for (final slot in const [AxoSlot.face, AxoSlot.head]) {
    final item = outfit[slot];
    if (item != null) _accessory(canvas, item, pose);
  }
  canvas.restore();

  canvas.restore();
}

/// Rotates and scales about [pivot].
void _about(Canvas canvas, Offset pivot, {double rot = 0, double sx = 1, double sy = 1}) {
  if (rot == 0 && sx == 1 && sy == 1) return;
  canvas.translate(pivot.dx, pivot.dy);
  if (rot != 0) canvas.rotate(rot);
  if (sx != 1 || sy != 1) canvas.scale(sx, sy);
  canvas.translate(-pivot.dx, -pivot.dy);
}

// Each of the three stalks on a side sways about its own root, a little out
// of step with the one above, so they ripple instead of moving as a block.
const _gillRootsRight = [Offset(238, 152), Offset(234, 124), Offset(226, 108)];
const _gillRootsLeft = [Offset(106, 152), Offset(111, 124), Offset(119, 108)];

void _gills(Canvas canvas, AxoGeometry g, Paint paint, AxoPose pose) {
  for (var i = 0; i < 3; i++) {
    final swing = pose.gillSwing * (0.8 + 0.2 * i) * math.sin(pose.gillPhase - i * 0.75);
    canvas.save();
    _about(canvas, _gillRootsRight[i], rot: swing);
    canvas.drawPath(g.gillsRight[i], paint);
    canvas.restore();
    canvas.save();
    _about(canvas, _gillRootsLeft[i], rot: -swing);
    canvas.drawPath(g.gillsLeft[i], paint);
    canvas.restore();
  }
}

const _ink = Color(0xFF16141C);

void _eyes(Canvas canvas, AxoGeometry g, AxoMorph morph, AxoPose pose) {
  if (pose.happyEyes) {
    final arc = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    for (final p in g.happyEyes) {
      canvas.drawPath(p, arc);
    }
    return;
  }

  const r = AxoGeometry.eyeRadius;
  final look = Offset(pose.gaze.dx.clamp(-7.0, 7.0), pose.gaze.dy.clamp(-5.0, 5.0));
  final white = Paint()..color = Colors.white;
  final lid = Paint()..color = morph.body;
  final lash = Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.5
    ..strokeCap = StrokeCap.round;

  for (final (eye, big, small) in const [
    (AxoGeometry.eyeLeft, Offset(5.75, -2.93), Offset(-11.47, 10.18)),
    (AxoGeometry.eyeRight, Offset(-7.24, -2.84), Offset(10.17, 10.03)),
  ]) {
    final c = eye + look * 0.55;
    canvas.drawCircle(c, r, Paint()..color = _ink);
    // The shines slide further than the eye, which reads as the eye turning.
    final shine = c + look * 0.5;
    canvas.drawCircle(shine + big, 14.43, white);
    canvas.drawCircle(shine + small, 5.77, white);

    final shut = pose.lids.clamp(0.0, 1.0);
    if (shut > 0.02) {
      // Upper lid comes most of the way down, the lower one meets it.
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r + 0.8)));
      final meet = c.dy + r * 0.18;
      final upper = (c.dy - r - 2) + (meet - (c.dy - r - 2)) * shut;
      final lower = (c.dy + r + 2) - ((c.dy + r + 2) - meet) * shut;
      final dip = 3 + 6 * shut;
      final left = c.dx - r - 3, right = c.dx + r + 3;
      canvas.drawPath(
        Path()
          ..moveTo(left, c.dy - r - 4)
          ..lineTo(right, c.dy - r - 4)
          ..lineTo(right, upper)
          ..quadraticBezierTo(c.dx, upper + dip * 2, left, upper)
          ..close(),
        lid,
      );
      canvas.drawPath(
        Path()
          ..moveTo(left, c.dy + r + 4)
          ..lineTo(right, c.dy + r + 4)
          ..lineTo(right, lower)
          ..quadraticBezierTo(c.dx, lower + dip * 2, left, lower)
          ..close(),
        lid,
      );
      canvas.restore();
      if (shut > 0.55) {
        // The lash line along the upper lid; at fully shut it's a ‿ curve.
        final inset = r * (1 - math.sqrt(1 - math.pow(((upper - c.dy) / r).clamp(-1.0, 1.0), 2)));
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - r + inset + 1, upper + 1)
            ..quadraticBezierTo(c.dx, upper + dip * 2 + 1, c.dx + r - inset - 1, upper + 1),
          lash..color = _ink.withValues(alpha: ((shut - 0.55) / 0.3).clamp(0.0, 1.0)),
        );
      }
    }
  }
}

void _freckles(Canvas canvas, AxoMorph morph, List<Offset> spots, double time, int seed) {
  switch (morph.freckles) {
    case Freckles.none:
      return;
    case Freckles.spots:
      final paint = Paint()..color = morph.freckleColor;
      for (final (i, p) in spots.indexed) {
        canvas.drawCircle(p, 3.2 + ((i + seed) % 3) * 0.9, paint);
      }
    case Freckles.stars:
      for (final (i, p) in spots.indexed) {
        final twinkle = 0.55 + 0.45 * math.sin(time * 2.2 + i * 1.7 + seed);
        _star(canvas, p, 4.5 + ((i + seed) % 3) * 1.2, morph.freckleColor.withValues(alpha: twinkle));
      }
  }
}

/// A four-pointed sparkle.
void _star(Canvas canvas, Offset c, double r, Color color) {
  final w = r * 0.28;
  canvas.drawPath(
    Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + w, c.dy - w, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + w, c.dy + w, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - w, c.dy + w, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - w, c.dy - w, c.dx, c.dy - r)
      ..close(),
    Paint()..color = color,
  );
}

void sparkle(Canvas canvas, Offset c, double r, Color color) => _star(canvas, c, r, color);

Paint _fill(int argb) => Paint()..color = Color(argb);

Paint _line(int argb, double width) => Paint()
  ..color = Color(argb)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Path heartPath(Offset c, double r) => Path()
  ..moveTo(c.dx, c.dy + r * 0.95)
  ..cubicTo(c.dx - r * 1.35, c.dy + r * 0.05, c.dx - r * 0.95, c.dy - r * 1.05, c.dx, c.dy - r * 0.4)
  ..cubicTo(c.dx + r * 0.95, c.dy - r * 1.05, c.dx + r * 1.35, c.dy + r * 0.05, c.dx, c.dy + r * 0.95)
  ..close();

void _accessory(Canvas canvas, Accessory item, AxoPose pose) {
  switch (item) {
    case Accessory.bow:
      _bow(canvas);
    case Accessory.sprout:
      _sprout(canvas, pose);
    case Accessory.flowerCrown:
      _flowerCrown(canvas);
    case Accessory.beanie:
      _beanie(canvas);
    case Accessory.partyHat:
      _partyHat(canvas);
    case Accessory.sunHat:
      _sunHat(canvas);
    case Accessory.headphones:
      _headphones(canvas);
    case Accessory.crown:
      _crown(canvas);
    case Accessory.roundGlasses:
      _roundGlasses(canvas);
    case Accessory.heartGlasses:
      _heartGlasses(canvas);
    case Accessory.sunglasses:
      _sunglasses(canvas);
    case Accessory.bowTie:
      _bowTie(canvas);
    case Accessory.bandana:
      _bandana(canvas);
    case Accessory.scarf:
      _scarf(canvas);
  }
}

void _bow(Canvas canvas) {
  canvas.save();
  canvas.translate(224, 92);
  canvas.rotate(0.32);
  canvas.scale(1.2);
  const main = 0xFFFF86AE, dark = 0xFFE8578A;
  final tails = Path()
    ..moveTo(-4, 3)
    ..lineTo(-15, 26)
    ..lineTo(-9, 24)
    ..lineTo(-5, 30)
    ..lineTo(2, 6)
    ..close()
    ..moveTo(4, 3)
    ..lineTo(15, 25)
    ..lineTo(9, 24)
    ..lineTo(5, 30)
    ..lineTo(-2, 6)
    ..close();
  canvas.drawPath(tails, _fill(dark));
  final loops = Path()
    ..moveTo(0, 0)
    ..cubicTo(-8, -21, -37, -25, -39, -6)
    ..cubicTo(-41, 10, -14, 14, 0, 0)
    ..close()
    ..moveTo(0, 0)
    ..cubicTo(8, -21, 37, -25, 39, -6)
    ..cubicTo(41, 10, 14, 14, 0, 0)
    ..close();
  canvas.drawPath(loops, _fill(main));
  final folds = Path()
    ..moveTo(-6, -2)
    ..quadraticBezierTo(-20, -11, -29, -7)
    ..moveTo(6, -2)
    ..quadraticBezierTo(20, -11, 29, -7);
  canvas.drawPath(folds, _line(dark, 3));
  canvas.drawOval(Rect.fromCenter(center: const Offset(-27, -12), width: 10, height: 5), _fill(0x66FFFFFF));
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 13, height: 15), const Radius.circular(5)),
    _fill(dark),
  );
  canvas.restore();
}

void _sprout(Canvas canvas, AxoPose pose) {
  canvas.save();
  _about(canvas, const Offset(172, 90), rot: 0.12 * math.sin(pose.gillPhase * 0.5));
  canvas.drawPath(
    Path()
      ..moveTo(172, 92)
      ..cubicTo(170, 80, 176, 70, 173, 60),
    _line(0xFF5FAF4E, 5.5),
  );
  canvas.drawPath(
    Path()
      ..moveTo(173, 62)
      ..cubicTo(162, 45, 140, 46, 134, 55)
      ..cubicTo(146, 69, 165, 70, 173, 62)
      ..close(),
    _fill(0xFF86CF68),
  );
  canvas.drawPath(
    Path()
      ..moveTo(173, 60)
      ..cubicTo(183, 41, 206, 40, 213, 48)
      ..cubicTo(202, 62, 184, 66, 173, 60)
      ..close(),
    _fill(0xFF9BDB7B),
  );
  canvas.drawPath(
    Path()
      ..moveTo(170, 61)
      ..quadraticBezierTo(155, 56, 141, 56)
      ..moveTo(176, 59)
      ..quadraticBezierTo(192, 50, 205, 48),
    _line(0xFF63B24F, 2),
  );
  canvas.restore();
}

void _flowerCrown(Canvas canvas) {
  const leaf = 0xFF7CC56A;
  for (final (c, deg) in const [
    (Offset(125, 94), -32.0),
    (Offset(156, 86), -12.0),
    (Offset(189, 86), 12.0),
    (Offset(219, 92), 32.0),
  ]) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(deg * math.pi / 180);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 20, height: 9), _fill(leaf));
    canvas.restore();
  }
  for (final (c, petal) in const [
    (Offset(111, 101), 0xFFFFB3C7),
    (Offset(140, 89), 0xFFFFF6EE),
    (Offset(172, 85), 0xFFC9B6FF),
    (Offset(204, 88), 0xFFFFD3A3),
    (Offset(233, 100), 0xFFFFB3C7),
  ]) {
    final paint = _fill(petal);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5 - math.pi / 2;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * 6.8, 6.6, paint);
    }
    canvas.drawCircle(c, 4.6, _fill(0xFFF7C94B));
    canvas.drawCircle(c + const Offset(-1.3, -1.3), 1.4, _fill(0xAAFFFFFF));
  }
}

void _beanie(Canvas canvas) {
  const main = 0xFFF0806E, dark = 0xFFD9675A, brim = 0xFFE36D5F;
  final dome = Path()
    ..moveTo(98, 118)
    ..cubicTo(98, 68, 132, 40, 172, 40)
    ..cubicTo(212, 40, 246, 68, 246, 118)
    ..close();
  canvas.drawPath(dome, _fill(main));
  canvas.save();
  canvas.clipPath(dome);
  final knit = _line(dark, 2.6);
  for (final x in const [118.0, 140.0, 162.0, 182.0, 204.0, 226.0]) {
    canvas.drawPath(
      Path()
        ..moveTo(x, 118)
        ..quadraticBezierTo(x + (x - 172) * 0.12, 78, 172 + (x - 172) * 0.45, 42),
      knit,
    );
  }
  canvas.restore();
  final band = RRect.fromLTRBR(91, 99, 253, 127, const Radius.circular(14));
  canvas.drawRRect(band, _fill(brim));
  canvas.save();
  canvas.clipRRect(band);
  for (var x = 99.0; x < 250; x += 8) {
    canvas.drawLine(Offset(x, 102), Offset(x, 124), _line(0xFFC95A4E, 2));
  }
  canvas.restore();
  const puff = Offset(172, 38);
  final pom = _fill(0xFFFFF4E6);
  for (var i = 0; i < 7; i++) {
    final a = i * 2 * math.pi / 7;
    canvas.drawCircle(puff + Offset(math.cos(a), math.sin(a)) * 9, 7, pom);
  }
  canvas.drawCircle(puff, 11, pom);
  canvas.drawCircle(puff + const Offset(-4, -4), 4, _fill(0xFFFFFFFF));
}

void _partyHat(Canvas canvas) {
  canvas.save();
  canvas.translate(180, 94);
  canvas.rotate(0.2);
  final cone = Path()
    ..moveTo(-34, 0)
    ..lineTo(0, -88)
    ..lineTo(34, 0)
    ..quadraticBezierTo(0, 9, -34, 0)
    ..close();
  canvas.drawPath(cone, _fill(0xFF7CC8F7));
  canvas.save();
  canvas.clipPath(cone);
  final stripe = _fill(0xFFFFD45C);
  for (var i = -4; i < 6; i++) {
    final y = -88.0 + i * 22;
    canvas.drawPath(
      Path()
        ..moveTo(-40, y + 30)
        ..lineTo(40, y)
        ..lineTo(40, y + 10)
        ..lineTo(-40, y + 40)
        ..close(),
      stripe,
    );
  }
  canvas.restore();
  final trim = _fill(0xFFFFFFFF);
  for (var x = -30.0; x <= 30; x += 8.5) {
    canvas.drawCircle(Offset(x, 2.5 - (x * x) / 900), 5, trim);
  }
  final pom = _fill(0xFFFF8FB8);
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    canvas.drawCircle(Offset(math.cos(a) * 6, -90 + math.sin(a) * 6), 5.5, pom);
  }
  canvas.drawCircle(const Offset(0, -90), 6, pom);
  canvas.restore();
}

void _sunHat(Canvas canvas) {
  canvas.drawOval(Rect.fromCenter(center: const Offset(172, 102), width: 210, height: 46), _fill(0xFFF2D38C));
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(172, 102), width: 176, height: 34),
    _line(0xFFE3BF6E, 1.8),
  );
  final crown = Path()
    ..moveTo(124, 102)
    ..cubicTo(124, 62, 142, 48, 172, 48)
    ..cubicTo(202, 48, 220, 62, 220, 102)
    ..quadraticBezierTo(172, 110, 124, 102)
    ..close();
  canvas.drawPath(crown, _fill(0xFFF7DE9C));
  canvas.save();
  canvas.clipPath(crown);
  canvas.drawRect(const Rect.fromLTRB(118, 84, 226, 99), _fill(0xFFFF9DB5));
  canvas.restore();
  const flower = Offset(207, 90);
  for (var i = 0; i < 5; i++) {
    final a = i * 2 * math.pi / 5;
    canvas.drawCircle(flower + Offset(math.cos(a), math.sin(a)) * 5.5, 5, _fill(0xFFFFFFFF));
  }
  canvas.drawCircle(flower, 3.6, _fill(0xFFF7C94B));
}

void _headphones(Canvas canvas) {
  final band = Path()
    ..moveTo(95, 146)
    ..cubicTo(90, 82, 128, 56, 172, 56)
    ..cubicTo(216, 56, 254, 82, 249, 146);
  canvas.drawPath(band, _line(0xFFF5F2FF, 11));
  canvas.drawPath(band, _line(0xFFD7CCFF, 4));
  for (final x in const [88.0, 256.0]) {
    final cup = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, 152), width: 28, height: 50),
      const Radius.circular(13),
    );
    canvas.drawRRect(cup, _fill(0xFFB8A5FF));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 152), width: 12, height: 34), const Radius.circular(6)),
      _fill(0xFF9D86F5),
    );
    canvas.drawCircle(Offset(x - 5, 136), 3, _fill(0x88FFFFFF));
  }
}

void _crown(Canvas canvas) {
  final crown = Path()
    ..moveTo(131, 100)
    ..lineTo(124, 60)
    ..lineTo(150, 80)
    ..lineTo(172, 47)
    ..lineTo(194, 80)
    ..lineTo(220, 60)
    ..lineTo(213, 100)
    ..quadraticBezierTo(172, 106, 131, 100)
    ..close();
  canvas.drawPath(crown, _fill(0xFFF7C948));
  canvas.save();
  canvas.clipPath(crown);
  canvas.drawRect(const Rect.fromLTRB(120, 88, 224, 108), _fill(0xFFE9B232));
  canvas.restore();
  canvas.drawPath(crown, _line(0xFFE0A62A, 2));
  final ball = _fill(0xFFFFDC6E);
  for (final p in const [Offset(124, 60), Offset(172, 47), Offset(220, 60)]) {
    canvas.drawCircle(p, 6, ball);
  }
  canvas.drawCircle(const Offset(172, 94), 6.5, _fill(0xFFE8566C));
  canvas.drawCircle(const Offset(148, 95), 4.8, _fill(0xFF5AB6F0));
  canvas.drawCircle(const Offset(196, 95), 4.8, _fill(0xFF6CCB8B));
  canvas.drawLine(const Offset(133, 92), const Offset(128, 66), _line(0x88FFFFFF, 2.5));
}

const _eyeCentres = [AxoGeometry.eyeLeft, AxoGeometry.eyeRight];

void _temples(Canvas canvas, Paint paint) {
  canvas.drawLine(const Offset(97, 150), const Offset(86, 144), paint);
  canvas.drawLine(const Offset(246, 150), const Offset(258, 144), paint);
}

void _roundGlasses(Canvas canvas) {
  final frame = _line(0xFF6B4A3A, 6);
  for (final e in _eyeCentres) {
    canvas.drawCircle(e, 33, _fill(0x22FFFFFF));
    canvas.drawCircle(e, 33, frame);
    canvas.drawArc(Rect.fromCircle(center: e, radius: 24), 3.6, 0.9, false, _line(0x99FFFFFF, 4));
  }
  canvas.drawPath(
    Path()
      ..moveTo(163.5, 150)
      ..quadraticBezierTo(171.6, 140, 179.7, 150),
    frame,
  );
  _temples(canvas, frame);
}

void _heartGlasses(Canvas canvas) {
  final frame = _line(0xFFFF4F8B, 5.5);
  for (final e in _eyeCentres) {
    final heart = heartPath(e + const Offset(0, 2), 32);
    canvas.drawPath(heart, _fill(0x66FF7FAE));
    canvas.drawPath(heart, frame);
  }
  canvas.drawPath(
    Path()
      ..moveTo(162, 146)
      ..quadraticBezierTo(171.6, 138, 181, 146),
    frame,
  );
  _temples(canvas, frame);
}

void _sunglasses(Canvas canvas) {
  const dark = 0xFF2C2A3A;
  for (final e in _eyeCentres) {
    final lens = RRect.fromRectAndRadius(
      Rect.fromCenter(center: e + const Offset(0, 3), width: 68, height: 50),
      const Radius.circular(19),
    );
    canvas.drawRRect(lens, _fill(dark));
    canvas.drawLine(e + const Offset(-20, -2), e + const Offset(-9, -13), _line(0xB3FFFFFF, 4.5));
    canvas.drawCircle(e + const Offset(-4, -15), 2.4, _fill(0xB3FFFFFF));
  }
  canvas.drawPath(
    Path()
      ..moveTo(163, 147)
      ..quadraticBezierTo(171.6, 140, 180, 147),
    _line(dark, 6),
  );
  _temples(canvas, _line(dark, 5));
}

void _bowTie(Canvas canvas) {
  canvas.save();
  canvas.translate(172, 243);
  const main = 0xFF4C7FE0;
  final wings = Path()
    ..moveTo(0, 0)
    ..lineTo(-25, -13)
    ..quadraticBezierTo(-30, 0, -25, 13)
    ..close()
    ..moveTo(0, 0)
    ..lineTo(25, -13)
    ..quadraticBezierTo(30, 0, 25, 13)
    ..close();
  canvas.drawPath(wings, _fill(main));
  canvas.drawPath(wings, _line(main, 4));
  final dot = _fill(0xCCFFFFFF);
  for (final p in const [Offset(-15, -4), Offset(-18, 6), Offset(15, -4), Offset(18, 6)]) {
    canvas.drawCircle(p, 2.2, dot);
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 11, height: 13), const Radius.circular(4)),
    _fill(0xFF3A68C2),
  );
  canvas.restore();
}

void _bandana(Canvas canvas) {
  final cloth = Path()
    ..moveTo(122, 229)
    ..quadraticBezierTo(172, 246, 222, 229)
    ..lineTo(178, 288)
    ..quadraticBezierTo(172, 295, 166, 288)
    ..close();
  canvas.drawPath(cloth, _fill(0xFF5AA9E6));
  canvas.save();
  canvas.clipPath(cloth);
  final dot = _fill(0xDDFFFFFF);
  for (final p in const [
    Offset(140, 242),
    Offset(160, 250),
    Offset(184, 250),
    Offset(204, 242),
    Offset(172, 264),
    Offset(156, 268),
    Offset(188, 268),
    Offset(172, 282),
  ]) {
    canvas.drawCircle(p, 2.6, dot);
  }
  canvas.restore();
  canvas.drawPath(cloth, _line(0xFF3F8DCC, 2.5));
}

void _scarf(Canvas canvas) {
  const red = 0xFFE9505A, darker = 0xFFD54350;
  final tail = Path()
    ..moveTo(194, 246)
    ..lineTo(219, 243)
    ..lineTo(226, 300)
    ..lineTo(202, 304)
    ..close();
  canvas.drawPath(tail, _fill(darker));
  canvas.save();
  canvas.clipPath(tail);
  for (final y in const [262.0, 280.0]) {
    canvas.drawLine(Offset(190, y + 4), Offset(232, y), _line(0xEEFFFFFF, 5));
  }
  canvas.restore();
  final fringe = _line(darker, 3);
  for (var i = 0; i < 5; i++) {
    final x = 205.0 + i * 5;
    canvas.drawLine(Offset(x, 303.5 - i * 0.8), Offset(x - 0.5, 311 - i * 0.8), fringe);
  }
  final band = Path()
    ..moveTo(119, 228)
    ..cubicTo(148, 242, 196, 242, 225, 228)
    ..lineTo(227, 249)
    ..cubicTo(198, 264, 146, 264, 117, 249)
    ..close();
  canvas.drawPath(band, _fill(red));
  canvas.save();
  canvas.clipPath(band);
  canvas.drawPath(
    Path()
      ..moveTo(115, 240)
      ..cubicTo(146, 255, 198, 255, 229, 240),
    _line(0xEEFFFFFF, 5),
  );
  canvas.restore();
}
