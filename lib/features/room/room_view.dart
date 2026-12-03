import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/axo_painter.dart';
import '../../core/theme/look_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/svg_path.dart';
import 'furniture.dart';

/// Where things go in the room. The room is designed 360 units wide (the
/// home screen prototype); [at] turns those units into screen points. It
/// fills the width on phones and stops growing on tall or wide screens, so
/// the goals below always have room.
class RoomLayout {
  RoomLayout(Size size, double topInset) {
    scale = math.min(size.width / 360, size.height * 0.47 / 330).clamp(0.5, 3.0).toDouble();
    left = (size.width - 360 * scale) / 2;
    // The design's status bar was 30 units; the real one is [topInset].
    top = topInset - 30 * scale;
  }

  /// The whole room, from the top of the porthole to the floor, fitted
  /// into [size]. For previews.
  RoomLayout.framed(Size size) {
    scale = math.min(size.width / 360, size.height / 300);
    left = (size.width - 360 * scale) / 2;
    top = (size.height - 300 * scale) / 2 - 24 * scale;
  }

  late final double scale;
  late final double left;
  late final double top;

  Offset at(double x, double y) => Offset(left + x * scale, top + y * scale);

  /// Where the room ends and the goals begin.
  double get bottom => top + 318 * scale;

  /// The axolotl's feet and the jellyfish, in screen points.
  Offset get axoFeet => at(180, 304);
  Offset get buddy => at(250.6, 287);
}

/// The room: wall, porthole, door, floor and the furniture in [setup].
/// Fish swim past the windows and bubbles drift up; all still when the
/// system asks for reduced motion.
class RoomView extends ConsumerStatefulWidget {
  const RoomView({
    super.key,
    required this.setup,
    required this.morph,
    this.outfit = AxoOutfit.none,
    this.look,
    this.framed = false,
  });

  final RoomSetup setup;

  /// For the portrait on the wall.
  final AxoMorph morph;
  final AxoOutfit outfit;

  /// Shown instead of the saved look, for the Theme page's preview.
  final LookSettings? look;

  /// Fit the whole room in the box (see [RoomLayout.framed]) instead of
  /// laying it out as the home screen.
  final bool framed;

  @override
  ConsumerState<RoomView> createState() => _RoomViewState();
}

class _RoomViewState extends ConsumerState<RoomView> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(hours: 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LookSettings look = widget.look ?? ref.watch(lookSettingsProvider);
    final topInset = MediaQuery.paddingOf(context).top;
    Widget room = RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) => CustomPaint(
          size: constraints.biggest,
          painter: RoomPainter(
            palette: context.wm,
            setup: widget.setup,
            morph: widget.morph,
            outfit: widget.outfit,
            layout: widget.framed ? RoomLayout.framed(constraints.biggest) : RoomLayout(constraints.biggest, topInset),
            clock: _clock,
          ),
        ),
      ),
    );
    if (look.blur > 0) {
      room = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: look.blur, sigmaY: look.blur, tileMode: TileMode.clamp),
        child: room,
      );
    }
    final neutral = look.brightness == 1 && look.contrast == 1 && look.saturation == 1 && look.hue == 0;
    if (!neutral) {
      room = ColorFiltered(
        colorFilter: ColorFilter.matrix(
          lookMatrix(brightness: look.brightness, contrast: look.contrast, saturation: look.saturation, hue: look.hue),
        ),
        child: room,
      );
    }
    return ExcludeSemantics(child: room);
  }
}

class RoomPainter extends CustomPainter {
  RoomPainter({
    required this.palette,
    required this.setup,
    required this.morph,
    required this.outfit,
    required this.layout,
    required this.clock,
  }) : super(repaint: clock);

  final WmPalette palette;
  final RoomSetup setup;
  final AxoMorph morph;
  final AxoOutfit outfit;
  final RoomLayout layout;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 3600;
    final s = layout.scale;
    canvas.save();
    canvas.translate(layout.left, layout.top);
    canvas.scale(s);
    // The wall and floor run past the design's edges on wide screens.
    final l = -layout.left / s - 1, r = (size.width - layout.left) / s + 1;
    final c = RoomColors(palette);
    final room = _Room(canvas, c, t);

    final top = -layout.top / s - 1;
    canvas.drawRect(
      Rect.fromLTRB(l, top, r, 361),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, top), const Offset(0, 290), [
          Color.lerp(c.wall, Colors.white, 0.35)!,
          c.wall,
        ]),
    );
    room.wallpaper(l, r, top);
    room.wallBubbles(l, r);
    room.sunbeam();
    room.fairyLights(l, r);
    room.porthole();
    room.door();
    final wall = setup[RoomSlot.wall];
    if (wall != null) room.furniture(wall, const Offset(68, 140), morph: morph, outfit: outfit);
    room.floor(l, r);
    room.floorDetails();
    final rug = setup[RoomSlot.rug];
    if (rug != null) room.furniture(rug, const Offset(180, 304));
    final seat = setup[RoomSlot.seat];
    if (seat != null) room.furniture(seat, const Offset(68, 250));
    final floor = setup[RoomSlot.floor];
    if (floor != null) room.furniture(floor, const Offset(112, 292));
    room.buddyShadow();
    room.driftingBubbles(l, r);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RoomPainter old) =>
      old.palette != palette ||
      old.setup != setup ||
      old.morph != morph ||
      old.outfit != outfit ||
      old.layout.scale != layout.scale ||
      old.layout.left != layout.left ||
      old.layout.top != layout.top;
}

/// The room's colours, from the Ocean Blue design, recoloured for the theme.
class RoomColors {
  RoomColors(WmPalette p)
    : wall = p.light,
      floor = p.pale,
      floorShade = p.tint(const Color(0xFF7FC2FF)),
      water = p.tint(const Color(0xFF0059FF)),
      waterDeep = p.tint(const Color(0xFF0046CC)),
      rivet = p.pale,
      shell = p.bar,
      shellLight = p.tint(const Color(0xFF66B6FF)),
      shellInside = p.tint(const Color(0xFF0054A3)),
      shellInsideDeep = p.tint(const Color(0xFF003F7D)),
      stand = p.tint(const Color(0xFF1B90FF)),
      door = p.tint(const Color(0xFF6DB8FF)),
      pebble = p.tint(const Color(0xFF69A0D4)),
      pebbleLight = p.tint(const Color(0xFF8DB9E2)),
      fish = [p.tint(const Color(0xFF66B5FF)), p.tint(const Color(0xFF40A2FF)), p.tint(const Color(0xFFBFE0FF))],
      fishTail = p.tint(const Color(0xFF0083FF)),
      soft = p.soft,
      deep = p.deep;

  final Color wall;
  final Color floor;
  final Color floorShade;
  final Color water;
  final Color waterDeep;
  final Color rivet;
  final Color shell;
  final Color shellLight;
  final Color shellInside;
  final Color shellInsideDeep;
  final Color stand;
  final Color door;
  final Color pebble;
  final Color pebbleLight;
  final List<Color> fish;
  final Color fishTail;
  final Color soft;
  final Color deep;
}

Paint _p(Color c) => Paint()..color = c;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

final _white = Paint()..color = Colors.white;

/// Draws the room's pieces, in design units.
class _Room {
  _Room(this.canvas, this.c, this.t);

  final Canvas canvas;
  final RoomColors c;
  final double t;

  /// Soft vertical stripes, like wallpaper.
  void wallpaper(double l, double r, double top) {
    final stripe = _p(Colors.white.withValues(alpha: 0.14));
    for (var x = (l / 28).floor() * 28.0; x < r; x += 28) {
      canvas.drawRect(Rect.fromLTRB(x, top, x + 12, 361), stripe);
    }
  }

  /// A string of little lights on each side of the porthole, twinkling.
  void fairyLights(double l, double r) {
    const colors = [Color(0xFFFFE07A), Color(0xFFFF9EC4), Color(0xFF9EF0D0), Color(0xFFC9B8FF)];
    final wire = _stroke(Colors.white.withValues(alpha: 0.85), 1.2);
    var n = 0;
    for (final (a, b, sag) in [
      (Offset(l, 74), const Offset(131, 92), 30.0),
      (const Offset(229, 92), Offset(r, 74), 30.0),
    ]) {
      final mid = Offset((a.dx + b.dx) / 2, math.max(a.dy, b.dy) + sag);
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy),
        wire,
      );
      final count = ((b.dx - a.dx) / 17).floor();
      for (var i = 1; i < count; i++) {
        final u = i / count;
        // A point on the curve, and the bulb hanging just under it.
        final p = Offset(
          (1 - u) * (1 - u) * a.dx + 2 * (1 - u) * u * mid.dx + u * u * b.dx,
          (1 - u) * (1 - u) * a.dy + 2 * (1 - u) * u * mid.dy + u * u * b.dy,
        );
        final color = colors[n % colors.length];
        final glow = 0.55 + 0.45 * math.sin(t * 1.8 + n * 1.3);
        final bulb = p + const Offset(0, 4);
        canvas.drawCircle(
          bulb,
          9,
          Paint()
            ..shader = ui.Gradient.radial(bulb, 9, [color.withValues(alpha: 0.45 * glow), color.withValues(alpha: 0)]),
        );
        canvas.drawLine(p, bulb, wire);
        canvas.drawOval(Rect.fromCenter(center: bulb, width: 5.6, height: 7), _p(color));
        canvas.drawCircle(bulb + const Offset(-1, -1.4), 1, _p(Colors.white.withValues(alpha: 0.8)));
        n++;
      }
    }
  }

  /// Sand specks, a shell, a starfish and a pebble, so the floor isn't bare.
  void floorDetails() {
    final speck = _p(c.floorShade.withValues(alpha: 0.45));
    var seed = 7;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    for (var i = 0; i < 46; i++) {
      final x = next() * 380 - 10;
      final y = 284 + next() * 30;
      // Keep the specks out from under the furniture and the two friends.
      if ((x - 180).abs() < 40 || (x - 68).abs() < 34 || (x - 251).abs() < 22) continue;
      canvas.drawCircle(Offset(x, y), 0.8 + next() * 0.9, speck);
    }
    // A little pink scallop shell.
    canvas.save();
    canvas.translate(334, 303);
    canvas.rotate(-0.2);
    final shell = Path()..moveTo(-7, 3);
    for (var k = 0; k < 5; k++) {
      final a0 = math.pi + k * math.pi / 5, a1 = math.pi + (k + 1) * math.pi / 5, am = (a0 + a1) / 2;
      shell.quadraticBezierTo(9 * math.cos(am), 3 + 9 * math.sin(am), 7 * math.cos(a1), 3 + 7 * math.sin(a1));
    }
    shell.close();
    canvas.drawPath(shell, _p(const Color(0xFFFFC2D2)));
    for (var k = 1; k < 5; k++) {
      final a = math.pi + k * math.pi / 5;
      canvas.drawLine(
        const Offset(0, 3),
        Offset(6 * math.cos(a), 3 + 6 * math.sin(a)),
        _stroke(const Color(0xFFF59AB6), 0.9),
      );
    }
    canvas.restore();
    // A starfish.
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5 + 0.3;
      final rad = i.isEven ? 6.5 : 2.8;
      final p = Offset(24 + rad * math.cos(a), 300 + rad * math.sin(a) * 0.8);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), _p(const Color(0xFFFFB066)));
    // A smooth pebble.
    canvas.drawOval(Rect.fromCenter(center: const Offset(146, 308), width: 9, height: 5), _p(c.pebbleLight));
  }

  void wallBubbles(double l, double r) {
    // Big faint circles, like light through water on the wall.
    final paint = _p(Colors.white.withValues(alpha: 0.16));
    for (final (x, y, rad) in const [
      (30.0, 120.0, 26.0),
      (318.0, 150.0, 18.0),
      (110.0, 40.0, 12.0),
      (262.0, 110.0, 10.0),
    ]) {
      canvas.drawCircle(Offset(x, y + math.sin(t * 0.4 + x) * 3), rad, paint);
    }
  }

  void sunbeam() {
    final shimmer = 0.75 + 0.25 * math.sin(t * 0.9);
    canvas.drawPath(
      Path()
        ..moveTo(146, 112)
        ..lineTo(214, 112)
        ..lineTo(272, 300)
        ..lineTo(140, 300)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(180, 112),
          const Offset(200, 300),
          [Colors.white.withValues(alpha: 0.22 * shimmer), Colors.white.withValues(alpha: 0)],
        ),
    );
  }

  void _fish(Offset at, double size, Color body, {bool left = false}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    if (left) canvas.scale(-1, 1);
    canvas.scale(size);
    canvas.drawPath(
      Path()
        ..moveTo(-2.4, 0)
        ..lineTo(-4.8, 1.2)
        ..lineTo(-4.8, -1.2)
        ..close(),
      _p(c.fishTail),
    );
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 6, height: 4), _p(body));
    canvas.drawCircle(const Offset(1.4, -0.4), 0.55, _p(const Color(0xFF14141C)));
    canvas.restore();
  }

  void porthole() {
    const centre = Offset(180, 94);
    final window = Path()..addOval(Rect.fromCircle(center: centre, radius: 50));
    canvas.drawPath(
      window,
      Paint()..shader = ui.Gradient.linear(const Offset(150, 44), const Offset(210, 144), [c.waterDeep, c.water]),
    );
    canvas.save();
    canvas.clipPath(window);
    // Light bands, gently shimmering.
    final shimmer = 0.85 + 0.15 * math.sin(t * 1.1);
    for (final (w, h, m, a) in const [
      (12.8913, 85.9051, [-0.650408, 0.759585, 0.759585, 0.650408, 134.132, 82.3346], 0.4),
      (18.6225, 101.836, [-0.650408, 0.759585, 0.759585, 0.650408, 145.112, 55.0], 0.5),
    ]) {
      canvas.save();
      canvas.transform(_matrix(m));
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _p(Colors.white.withValues(alpha: a * shimmer)));
      canvas.restore();
    }
    // A little school of fish crossing, and a few slower ones.
    for (final (i, (y, speed, size)) in const [
      (72.0, 7.0, 1.0),
      (76.0, 7.0, 1.0),
      (93.0, 4.5, 1.0),
      (98.0, 4.5, 0.55),
      (102.0, 5.5, 1.0),
      (110.0, 3.2, 0.75),
    ].indexed) {
      final x = 118 + ((t * speed + i * 37 + (i == 1 ? 9 : 0)) % 140);
      _fish(Offset(x, y + math.sin(t * 1.8 + i) * 1.4), size, c.fish[i % 3]);
    }
    for (var i = 0; i < 3; i++) {
      final rise = (t * 9 + i * 33) % 110;
      canvas.drawCircle(
        Offset(160 + i * 18 + math.sin(t + i) * 3, 150 - rise),
        1.2 + i * 0.4,
        _stroke(Colors.white.withValues(alpha: 0.6), 0.7),
      );
    }
    canvas.restore();
    canvas.drawCircle(const Offset(180, 95), 51.3268, _stroke(Colors.white, 7.34643));
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: 43),
      3.5,
      0.8,
      false,
      _stroke(Colors.white.withValues(alpha: 0.35), 3),
    );
    for (final p in const [Offset(180, 44), Offset(129, 95), Offset(231, 95), Offset(180, 146)]) {
      canvas.drawCircle(p, 2, _p(c.rivet));
    }
  }

  void door() {
    canvas.drawRRect(RRect.fromLTRBR(260, 189, 340, 307, const Radius.circular(22.5)), _white);
    canvas.drawRRect(RRect.fromLTRBR(265, 193, 335, 304, const Radius.circular(20)), _p(c.door));
    const centre = Offset(301.417, 219);
    final window = Path()..addOval(Rect.fromCenter(center: centre, width: 35, height: 34.3));
    canvas.drawPath(window, _p(c.water));
    canvas.save();
    canvas.clipPath(window);
    canvas.save();
    canvas.transform(_matrix(const [0.665243, -0.746627, 0.76006, 0.649852, 283.333, 211.172]));
    canvas.drawRect(const Rect.fromLTWH(0, 0, 8.64909, 37.3026), _p(Colors.white.withValues(alpha: 0.3)));
    canvas.restore();
    _fish(Offset(282 + (t * 3) % 40, 223 + math.sin(t * 1.5) * 1.2), 1, c.fish[2]);
    _fish(Offset(320 - (t * 2.2 + 17) % 40, 213.6), 0.62, c.fish[0], left: true);
    canvas.restore();
    canvas.drawRect(const Rect.fromLTWH(299.286, 201.857, 2.85714, 34.2857), _white);
    canvas.drawCircle(const Offset(301, 219), 18.5, _stroke(Colors.white, 3));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(301, 271), width: 30, height: 40),
      _p(Colors.white.withValues(alpha: 0.6)),
    );
    canvas.drawCircle(const Offset(273, 258), 3.4, _white);
    canvas.drawCircle(const Offset(273, 259.2), 3.4, _p(c.floorShade.withValues(alpha: 0.5)));
    canvas.drawCircle(const Offset(273, 258), 3, _white);
  }

  void floor(double l, double r) {
    final w = math.max(491.0, (r - l) * 1.36);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(178.5, 314), width: w, height: 82),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 273), const Offset(0, 312), [
          Color.lerp(c.floor, Colors.white, 0.3)!,
          c.floor,
        ]),
    );
    // Below the curve the floor melts into the page, with no edge.
    canvas.drawRect(
      Rect.fromLTRB(l, 314, r, 450),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 314),
          const Offset(0, 450),
          [
            c.floor,
            c.floor,
            c.floor.withValues(alpha: 0),
          ],
          [0, 0.45, 1],
        ),
    );
  }

  void buddyShadow() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(251.5, 304), width: 40, height: 12), _p(c.floorShade));
  }

  void driftingBubbles(double l, double r) {
    final ring = _stroke(Colors.white.withValues(alpha: 0.55), 1.1);
    final fill = _p(Colors.white.withValues(alpha: 0.12));
    for (final (i, x) in const [24.0, 148.0, 228.0, 336.0, 92.0].indexed) {
      final period = 11.0 + i * 1.7;
      final u = ((t + i * 4.3) % period) / period;
      final y = 300 - u * 300;
      final p = Offset(x + math.sin(u * 9 + i) * 5, y);
      final rad = 2.2 + (i % 3) * 1.1;
      final fade = u < 0.1 ? u / 0.1 : (u > 0.85 ? (1 - u) / 0.15 : 1.0);
      canvas.drawCircle(p, rad, fill..color = Colors.white.withValues(alpha: 0.12 * fade));
      canvas.drawCircle(p, rad, ring..color = Colors.white.withValues(alpha: 0.55 * fade));
    }
  }

  /// One piece of furniture, centred on [at].
  void furniture(Furniture f, Offset at, {AxoMorph morph = AxoMorph.mist, AxoOutfit outfit = AxoOutfit.none}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    switch (f) {
      case Furniture.eggChair:
        _eggChair();
      case Furniture.shellChair:
        _shellChair();
      case Furniture.beanBag:
        _beanBag();
      case Furniture.rock:
        _pebble();
      case Furniture.seaweed:
        _seaweed();
      case Furniture.coralReef:
        _coral();
      case Furniture.chest:
        _chest();
      case Furniture.shelf:
        _shelf();
      case Furniture.portrait:
        _portrait(morph, outfit);
      case Furniture.clock:
        _clock();
      case Furniture.stripeRug:
        _stripeRug();
      case Furniture.shellRug:
        _shellRug();
    }
    canvas.restore();
  }

  // The pieces below are drawn around (0, 0): seats and floor pieces stand
  // with their base near y = 44 / 6, wall pieces hang centred, rugs lie flat.

  void _eggChair() {
    // From the prototype: centre (68, 250) in room units.
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 50), width: 74, height: 11), _p(c.floorShade));
    canvas.drawRect(const Rect.fromLTRB(-6, 24, 6, 40), _p(c.stand));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 43), width: 44, height: 24), _p(c.stand));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 39.5), width: 30, height: 9),
      _p(Colors.white.withValues(alpha: 0.18)),
    );
    const outer = Rect.fromLTRB(-54, -61, 54, 34.5);
    canvas.drawOval(
      outer,
      Paint()..shader = ui.Gradient.linear(outer.topLeft, outer.bottomRight, [c.shellLight, c.shell]),
    );
    const inner = Rect.fromLTRB(-46, -55, 46, 28);
    canvas.drawOval(
      inner,
      Paint()..shader = ui.Gradient.linear(inner.topCenter, inner.bottomCenter, [c.shellInsideDeep, c.shellInside]),
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(0.5, 13.5), width: 77, height: 29), _white);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0.5, 18), width: 64, height: 14),
      _p(c.wall.withValues(alpha: 0.55)),
    );
    // A little cushion, propped up against the back.
    canvas.save();
    canvas.translate(-21, 3);
    canvas.rotate(-0.25);
    final pillow = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 25, height: 18),
      const Radius.circular(9),
    );
    canvas.drawRRect(pillow, _p(const Color(0xFFFFD1DE)));
    canvas.drawRRect(pillow.deflate(3.5), _stroke(Colors.white.withValues(alpha: 0.7), 1.2));
    canvas.drawCircle(Offset.zero, 1.6, _p(const Color(0xFFF7A8BF)));
    canvas.restore();
    canvas.drawArc(outer.deflate(5), 3.55, 0.75, false, _stroke(Colors.white.withValues(alpha: 0.4), 3));
  }

  void _shellChair() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 48), width: 96, height: 11), _p(c.floorShade));
    const base = Offset(0, 36);
    const rad = 58.0;
    final fan = Path()..moveTo(base.dx - rad, base.dy);
    const n = 7;
    for (var k = 0; k < n; k++) {
      final a0 = math.pi + k * math.pi / n, a1 = math.pi + (k + 1) * math.pi / n, am = (a0 + a1) / 2;
      fan.quadraticBezierTo(
        base.dx + (rad + 14) * math.cos(am),
        base.dy + (rad + 14) * math.sin(am),
        base.dx + rad * math.cos(a1),
        base.dy + rad * math.sin(a1),
      );
    }
    fan.close();
    canvas.drawPath(
      fan,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -30), base, [const Color(0xFFFFD6E2), const Color(0xFFFFB3C8)]),
    );
    final ridge = _stroke(const Color(0xFFF59AB6), 2.4);
    for (var k = 1; k < n; k++) {
      final a = math.pi + k * math.pi / n;
      canvas.drawLine(base, base + Offset(math.cos(a), math.sin(a)) * (rad - 2), ridge);
    }
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 40), width: 92, height: 16), _p(const Color(0xFFF59AB6)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 30), width: 78, height: 22),
        const Radius.circular(11),
      ),
      _p(const Color(0xFFFFF1F5)),
    );
    canvas.drawCircle(
      const Offset(0, 14),
      8,
      Paint()..shader = ui.Gradient.radial(const Offset(-3, 11), 10, [Colors.white, const Color(0xFFE8E4F4)]),
    );
  }

  void _beanBag() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 47), width: 104, height: 11), _p(c.floorShade));
    final blob = Path()
      ..moveTo(-46, 42)
      ..cubicTo(-56, 8, -26, -16, 2, -12)
      ..cubicTo(32, -16, 56, 10, 46, 42)
      ..quadraticBezierTo(0, 54, -46, 42)
      ..close();
    canvas.drawPath(
      blob,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -14), const Offset(0, 48), [
          const Color(0xFFD5C8FA),
          const Color(0xFFAE98EE),
        ]),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-28, 14)
        ..quadraticBezierTo(0, 30, 30, 12),
      _stroke(const Color(0xFF9A82E4).withValues(alpha: 0.7), 2.5),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-16, 0), width: 26, height: 11),
      _p(Colors.white.withValues(alpha: 0.35)),
    );
  }

  void _pebble() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 44, height: 7), _p(c.floorShade));
    canvas.drawPath(
      svgPath(
        'M20.164 2.577C20.164 7.415 11.173 6.726 0.082 6.726C-11.009 6.726 -20 7.415 -20 2.577C-20 -2.261 -11.009 -10 0.082 -10C11.173 -10 20.164 -2.261 20.164 2.577Z',
      ),
      _p(c.pebble),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-6, -4.5), width: 11, height: 4),
      _p(Colors.white.withValues(alpha: 0.35)),
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(23, 5), width: 10, height: 6), _p(c.pebbleLight));
  }

  void _seaweed() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 34, height: 8), _p(c.floorShade));
    for (final (dx, height, color, phase) in const [
      (-8.0, 66.0, Color(0xFF5DBB7D), 0.0),
      (3.0, 86.0, Color(0xFF47A86C), 1.3),
      (12.0, 56.0, Color(0xFF72CC90), 2.4),
    ]) {
      final left = <Offset>[], right = <Offset>[];
      for (var j = 0; j <= 14; j++) {
        final v = j / 14;
        final x = dx + math.sin(t * 1.4 + phase + v * 3) * 7 * v + math.sin(v * 8 + phase) * 1.6;
        final y = 6 - height * v;
        final w = 4.6 * (1 - v) + 1.2;
        left.add(Offset(x - w, y));
        right.add(Offset(x + w, y));
      }
      final frond = Path()..addPolygon([...left, ...right.reversed], true);
      canvas.drawPath(frond, _p(color));
    }
  }

  void _coral() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 46, height: 8), _p(c.floorShade));
    final back = _stroke(const Color(0xFFFF7489), 6);
    final front = _stroke(const Color(0xFFFF8E96), 6.5);
    final tips = _p(const Color(0xFFFFB3B8));
    for (final (paint, lines) in [
      (
        back,
        const [
          (Offset(-2, 4), Offset(-14, -26)),
          (Offset(-14, -26), Offset(-24, -40)),
          (Offset(-14, -26), Offset(-6, -44)),
        ],
      ),
      (
        front,
        const [
          (Offset(0, 6), Offset(0, -32)),
          (Offset(0, -16), Offset(14, -34)),
          (Offset(14, -34), Offset(12, -50)),
          (Offset(14, -34), Offset(25, -40)),
          (Offset(0, -32), Offset(-4, -48)),
        ],
      ),
    ]) {
      for (final (a, b) in lines) {
        canvas.drawLine(a, b, paint);
      }
    }
    for (final p in const [Offset(-24, -40), Offset(-6, -44), Offset(12, -50), Offset(25, -40), Offset(-4, -48)]) {
      canvas.drawCircle(p, 3.8, tips);
    }
    // A starfish at its foot.
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rad = i.isEven ? 7.5 : 3.2;
      final p = Offset(18 + rad * math.cos(a), 2 + rad * math.sin(a));
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), _p(const Color(0xFFF7B84B)));
  }

  void _chest() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 8), width: 54, height: 8), _p(c.floorShade));
    canvas.drawRRect(RRect.fromLTRBR(-20, -14, 20, 8, const Radius.circular(4)), _p(const Color(0xFFC98A4B)));
    canvas.drawPath(
      Path()
        ..moveTo(-22, -13)
        ..quadraticBezierTo(-22, -32, 0, -32)
        ..quadraticBezierTo(22, -32, 22, -13)
        ..close(),
      _p(const Color(0xFFD99D5C)),
    );
    final gold = _p(const Color(0xFFF2C14E));
    canvas.drawRect(const Rect.fromLTRB(-13, -30, -9, 8), gold);
    canvas.drawRect(const Rect.fromLTRB(9, -30, 13, 8), gold);
    canvas.drawRect(const Rect.fromLTRB(-22, -15, 22, -11), _p(const Color(0xFFE3AD3A)));
    canvas.drawRRect(RRect.fromLTRBR(-4.5, -16, 4.5, -5, const Radius.circular(2)), gold);
    canvas.drawCircle(const Offset(0, -11), 1.4, _p(const Color(0xFF6B4423)));
    for (final (p, phase) in const [(Offset(20, -36), 0.0), (Offset(-22, -30), 2.1), (Offset(4, -42), 4.0)]) {
      final a = (math.sin(t * 2.2 + phase) + 1) / 2;
      sparkle(canvas, p, 2 + 3 * a, const Color(0xFFFFE07A).withValues(alpha: 0.4 + 0.6 * a));
    }
  }

  void _shelf() {
    final wood = _p(const Color(0xFFC98F5A));
    canvas.drawRRect(RRect.fromLTRBR(-36, 16, 36, 22, const Radius.circular(2)), wood);
    for (final x in const [-26.0, 26.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 4, 22)
          ..lineTo(x + 4, 22)
          ..lineTo(x, 30)
          ..close(),
        _p(const Color(0xFFA8743F)),
      );
    }
    for (final (rect, color) in const [
      (Rect.fromLTWH(-30, -6, 8, 22), Color(0xFFFF9DB5)),
      (Rect.fromLTWH(-21, -10, 7, 26), Color(0xFF7FB8F5)),
      (Rect.fromLTWH(-13, -4, 6, 20), Color(0xFFF7C948)),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(1.5)), _p(color));
      canvas.drawLine(
        Offset(rect.left + 1.5, rect.top + 4),
        Offset(rect.right - 1.5, rect.top + 4),
        _stroke(Colors.white.withValues(alpha: 0.6), 1.2),
      );
    }
    canvas.save();
    canvas.translate(-2, 16);
    canvas.rotate(0.3);
    canvas.drawRRect(RRect.fromLTRBR(0, -20, 7, 0, const Radius.circular(1.5)), _p(const Color(0xFF9BDB7B)));
    canvas.restore();
    // A potted plant.
    final leaf = _p(const Color(0xFF6CC58A));
    for (final (dx, a) in const [(-5.0, -0.5), (0.0, 0.0), (5.0, 0.5)]) {
      canvas.save();
      canvas.translate(22 + dx * 0.4, 2);
      canvas.rotate(a + 0.05 * math.sin(t * 1.2 + dx));
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, -8), width: 7, height: 16), leaf);
      canvas.restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo(15, 4)
        ..lineTo(29, 4)
        ..lineTo(27, 16)
        ..lineTo(17, 16)
        ..close(),
      _p(const Color(0xFFE8A27C)),
    );
  }

  void _portrait(AxoMorph morph, AxoOutfit outfit) {
    canvas.drawLine(const Offset(0, -30), const Offset(-18, -20), _stroke(c.soft, 1.3));
    canvas.drawLine(const Offset(0, -30), const Offset(18, -20), _stroke(c.soft, 1.3));
    canvas.drawCircle(const Offset(0, -30), 2, _p(c.soft));
    canvas.drawRRect(RRect.fromLTRBR(-25, -21, 25, 23, const Radius.circular(7)), _white);
    final inside = RRect.fromLTRBR(-20, -16, 20, 18, const Radius.circular(4.5));
    canvas.drawRRect(
      inside,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -16), const Offset(0, 18), [const Color(0xFFFFE3EC), c.wall]),
    );
    canvas.save();
    canvas.clipRRect(inside);
    canvas.translate(-14.5, -13);
    paintAxo(canvas, const Size(29, 35), morph, outfit, AxoPose.rest);
    canvas.restore();
  }

  void _clock() {
    final now = DateTime.now();
    canvas.drawCircle(Offset.zero, 22, _p(c.shell));
    canvas.drawCircle(Offset.zero, 18, _white);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final d = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(d * 14.5, d * (i % 3 == 0 ? 11.5 : 13), _stroke(c.soft, i % 3 == 0 ? 2 : 1.3));
    }
    final minute = (now.minute + now.second / 60) / 60 * 2 * math.pi;
    final hour = ((now.hour % 12) + now.minute / 60) / 12 * 2 * math.pi;
    canvas.drawLine(Offset.zero, Offset(math.sin(hour), -math.cos(hour)) * 8.5, _stroke(c.shellInside, 3));
    canvas.drawLine(Offset.zero, Offset(math.sin(minute), -math.cos(minute)) * 12.5, _stroke(c.deep, 2.2));
    canvas.drawCircle(Offset.zero, 2.2, _p(c.shellInside));
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 20),
      3.6,
      0.8,
      false,
      _stroke(Colors.white.withValues(alpha: 0.5), 2),
    );
  }

  void _stripeRug() {
    final colors = [c.soft, Colors.white.withValues(alpha: 0.95)];
    for (var i = 0; i < 4; i++) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 136 - i * 26, height: 24 - i * 4.6),
        _p(colors[i % 2]),
      );
    }
  }

  void _shellRug() {
    final edge = _p(const Color(0xFFFFC2D2));
    for (var i = 0; i < 22; i++) {
      final a = i * 2 * math.pi / 22;
      canvas.drawCircle(Offset(math.cos(a) * 64, math.sin(a) * 11), 6, edge);
    }
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 128, height: 22), _p(const Color(0xFFFFDBE5)));
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 100, height: 15),
      _stroke(Colors.white.withValues(alpha: 0.9), 1.6),
    );
  }
}

Float64List _matrix(List<double> m) =>
    Float64List.fromList([m[0], m[1], 0, 0, m[2], m[3], 0, 0, 0, 0, 1, 0, m[4], m[5], 0, 1]);

/// One piece of furniture on its own, for the shop.
class FurniturePicture extends StatelessWidget {
  const FurniturePicture({super.key, required this.furniture, required this.size, this.morph = AxoMorph.mist});

  final Furniture furniture;
  final double size;
  final AxoMorph morph;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _FurniturePainter(furniture, context.wm, morph));
  }
}

class _FurniturePainter extends CustomPainter {
  _FurniturePainter(this.furniture, this.palette, this.morph);

  final Furniture furniture;
  final WmPalette palette;
  final AxoMorph morph;

  @override
  void paint(Canvas canvas, Size size) {
    // Each piece's bounds, so it fills the tile.
    final box = switch (furniture) {
      Furniture.eggChair => const Rect.fromLTRB(-56, -63, 56, 56),
      Furniture.shellChair => const Rect.fromLTRB(-62, -40, 62, 54),
      Furniture.beanBag => const Rect.fromLTRB(-54, -18, 54, 54),
      Furniture.rock => const Rect.fromLTRB(-24, -16, 30, 14),
      Furniture.seaweed => const Rect.fromLTRB(-24, -84, 28, 12),
      Furniture.coralReef => const Rect.fromLTRB(-30, -56, 30, 12),
      Furniture.chest => const Rect.fromLTRB(-28, -46, 28, 14),
      Furniture.shelf => const Rect.fromLTRB(-38, -16, 36, 32),
      Furniture.portrait => const Rect.fromLTRB(-27, -33, 27, 25),
      Furniture.clock => const Rect.fromLTRB(-24, -24, 24, 24),
      Furniture.stripeRug || Furniture.shellRug => const Rect.fromLTRB(-72, -18, 72, 18),
    };
    final scale = math.min(size.width / box.width, size.height / box.height) * 0.9;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-box.center.dx, -box.center.dy);
    _Room(canvas, RoomColors(palette), 0).furniture(furniture, Offset.zero, morph: morph);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FurniturePainter old) =>
      old.furniture != furniture || old.palette != palette || old.morph != morph;
}
