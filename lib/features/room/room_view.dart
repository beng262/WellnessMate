import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_geometry.dart';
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
  /// Extra space above the room on the home screen, in room units.
  static const _headroom = 22.0;

  RoomLayout(Size size, double topInset) {
    scale = math.min(size.width / 360, size.height * 0.47 / 330).clamp(0.5, 3.0).toDouble();
    left = (size.width - 360 * scale) / 2;
    // The design's status bar was 30 units; the real one is [topInset].
    // The room sits a little lower than the design, so the porthole and
    // lights have room under the menu and the drops.
    top = topInset - 30 * scale + _headroom * scale;
  }

  /// The whole room, from the top of the porthole to the floor, fitted
  /// into [size]. For previews.
  RoomLayout.framed(Size size) {
    scale = math.max(0.01, math.min(size.width / 360, size.height / 300));
    left = (size.width - 360 * scale) / 2;
    top = (size.height - 300 * scale) / 2 - 24 * scale;
  }

  /// Zoomed in on [region] of the room, fitted inside [size]. For the
  /// Market's close-ups of a wallpaper, door or floor.
  RoomLayout.focus(Size size, Rect region) {
    scale = math.max(0.01, math.min(size.width / region.width, size.height / region.height));
    left = size.width / 2 - region.center.dx * scale;
    top = size.height / 2 - region.center.dy * scale;
  }

  late final double scale;
  late final double left;
  late final double top;

  Offset at(double x, double y) => Offset(left + x * scale, top + y * scale);

  /// A point on screen, in room units.
  Offset toRoom(Offset screen) => Offset((screen.dx - left) / scale, (screen.dy - top) / scale);

  /// Where the room ends and the goals begin.
  double get bottom => top + 318 * scale;

  /// The axolotl's feet and the jellyfish, in screen points.
  Offset get axoFeet => at(180, 304);
  Offset get buddy => at(250.6, 287);
}

/// The furniture sprites in `assets/furniture/`, loaded once. A piece whose
/// sprite is missing or can't be read is drawn from code instead.
final furnitureSpritesProvider = FutureProvider<Map<Furniture, ui.Image>>((ref) async {
  final sprites = <Furniture, ui.Image>{};
  // All at once: one after another, the room showed its drawn stand-ins
  // for a moment before the pictures arrived.
  await Future.wait([
    for (final f in Furniture.values)
      () async {
        try {
          final data = await rootBundle.load(f.sprite);
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          sprites[f] = (await codec.getNextFrame()).image;
        } catch (_) {
          // Missing or broken: fall back to the drawn version.
        }
      }(),
  ]);
  return sprites;
});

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
    this.selected,
    this.restAt,
    this.growth = 1,
  });

  final RoomSetup setup;

  /// The piece picked up while arranging, outlined.
  final int? selected;

  /// The piece the axolotl is resting in, if it is.
  final int? restAt;

  /// How grown up the axolotl is.
  final double growth;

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
  late final _clock = AnimationController(vsync: this, duration: const Duration(hours: 1))..addListener(_onClock);

  /// Counts the frames the room's moving layer is drawn on. Its bubbles,
  /// fish and twinkles are slow, so about 30 a second look the same as
  /// every frame the screen can show, for half the work or less.
  final _frames = ValueNotifier<int>(0);
  Duration _lastFrame = Duration.zero;

  void _onClock() {
    final now = _clock.lastElapsedDuration ?? Duration.zero;
    if ((now - _lastFrame).inMilliseconds.abs() >= 30) {
      _lastFrame = now;
      _frames.value++;
    }
  }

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
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LookSettings look = widget.look ?? ref.watch(lookSettingsProvider);
    final topInset = MediaQuery.paddingOf(context).top;
    final sprites = ref.watch(furnitureSpritesProvider).value ?? const <Furniture, ui.Image>{};
    Widget room = LayoutBuilder(
      builder: (context, constraints) {
        // The wall and its wallpaper never move, so they're painted once and
        // kept; the rest is painted again in a layer of its own on top.
        Widget layer(RoomLayer layer) => RepaintBoundary(
          child: CustomPaint(
            size: constraints.biggest,
            painter: RoomPainter(
              palette: context.wm,
              setup: widget.setup,
              morph: widget.morph,
              outfit: widget.outfit,
              layout: widget.framed
                  ? RoomLayout.framed(constraints.biggest)
                  : RoomLayout(constraints.biggest, topInset),
              clock: _clock,
              frames: _frames,
              sprites: sprites,
              selected: widget.selected,
              restAt: widget.restAt,
              growth: widget.growth,
              layer: layer,
            ),
          ),
        );
        return Stack(children: [layer(RoomLayer.still), layer(RoomLayer.moving)]);
      },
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

/// Which of the room to paint: all of it, or one of the two layers the
/// home screen keeps apart. The wall and its wallpaper never move. All the
/// rest goes in the other, the floor too, since it's painted over the foot
/// of the door.
enum RoomLayer { all, still, moving }

class RoomPainter extends CustomPainter {
  RoomPainter({
    required this.palette,
    required this.setup,
    required this.morph,
    required this.outfit,
    required this.layout,
    required this.clock,
    Listenable? frames,
    this.sprites = const {},
    this.selected,
    this.restAt,
    this.growth = 1,
    this.layer = RoomLayer.all,
  }) : super(repaint: layer == RoomLayer.still ? null : (frames ?? clock));

  final RoomLayer layer;

  final WmPalette palette;
  final RoomSetup setup;
  final AxoMorph morph;
  final AxoOutfit outfit;
  final RoomLayout layout;
  final Animation<double> clock;
  final Map<Furniture, ui.Image> sprites;

  /// The piece picked up while arranging the room, outlined.
  final int? selected;

  /// The piece the axolotl is resting in: asleep in a bed, or napping in a
  /// chair or sofa. Null while it's up and about.
  final int? restAt;

  /// How grown up the axolotl is, for when it's resting.
  final double growth;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 3600;
    final s = layout.scale;
    canvas.save();
    canvas.translate(layout.left, layout.top);
    canvas.scale(s);
    // The wall and floor run past the design's edges on wide screens.
    final l = -layout.left / s - 1, r = (size.width - layout.left) / s + 1;
    final c = RoomColors(palette, setup);
    final room = _Room(canvas, c, t, palette.hueShift);

    final still = layer != RoomLayer.moving, moving = layer != RoomLayer.still;
    final top = -layout.top / s - 1;
    final bottom = (size.height - layout.top) / s + 1;
    if (still) {
      canvas.drawRect(
        Rect.fromLTRB(l, top, r, 361),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, top), const Offset(0, 290), [
            Color.lerp(c.wall, Colors.white, 0.35)!,
            c.wall,
          ]),
      );
      room.wallpaper(l, r, top);
    }
    if (!moving) {
      canvas.restore();
      return;
    }
    room.wallBubbles(l, r);
    room.sunbeam();
    room.fairyLights(l, r);
    room.window();
    room.door();
    // Pieces on the wall, then rugs and everything standing, back to front.
    final order = setup.drawOrder;
    void draw(int i) => room.piece(
      setup.pieces[i],
      morph: morph,
      outfit: outfit,
      sprite: sprites[setup.pieces[i].furniture],
      chosen: i == selected,
      sleeper: i == restAt ? (morph, outfit, growth) : null,
    );
    for (final i in order) {
      if (setup.pieces[i].furniture.slot == RoomSlot.wall) draw(i);
    }
    // The floor lies over the foot of the door and of anything hung low on
    // the wall, so it has to come after them, and runs on to the bottom of
    // the screen, under the goals.
    room.floor(l, r, bottom);
    room.floorDetails();
    for (final i in order) {
      if (setup.pieces[i].furniture.slot != RoomSlot.wall) draw(i);
    }
    room.buddyShadow();
    room.driftingBubbles(l, r);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RoomPainter old) {
    final reframed =
        old.layer != layer ||
        old.palette != palette ||
        old.layout.scale != layout.scale ||
        old.layout.left != layout.left ||
        old.layout.top != layout.top;
    // The wall changes only with its wallpaper, not as furniture is moved.
    if (layer == RoomLayer.still) {
      return reframed || old.setup.style(RoomPart.wallpaper) != setup.style(RoomPart.wallpaper);
    }
    return reframed || _changed(old);
  }

  bool _changed(RoomPainter old) =>
      old.palette != palette ||
      old.setup != setup ||
      old.selected != selected ||
      old.restAt != restAt ||
      old.growth != growth ||
      old.sprites != sprites ||
      old.morph != morph ||
      old.outfit != outfit ||
      old.layout.scale != layout.scale ||
      old.layout.left != layout.left ||
      old.layout.top != layout.top;
}

/// The room's colours, from the Ocean Blue design, recoloured for the theme,
/// with the wallpaper, window, door and floor chosen in [setup].
class RoomColors {
  RoomColors(WmPalette p, [RoomSetup setup = RoomSetup.starter])
    : wall = setup.style(RoomPart.wallpaper).colour ?? p.light,
      pattern = setup.style(RoomPart.wallpaper).pattern,
      floor = setup.style(RoomPart.ground).colour ?? p.pale,
      floorPattern = setup.style(RoomPart.ground).floorPattern,
      window = setup.style(RoomPart.window),
      floorShade = _shade(setup.style(RoomPart.ground).colour) ?? p.tint(const Color(0xFF7FC2FF)),
      woodDoor = setup.style(RoomPart.door) == RoomStyle.woodDoor,
      water = p.tint(const Color(0xFF0059FF)),
      waterDeep = p.tint(const Color(0xFF0046CC)),
      rivet = p.pale,
      shell = p.bar,
      shellLight = p.tint(const Color(0xFF66B6FF)),
      shellInside = p.tint(const Color(0xFF0054A3)),
      shellInsideDeep = p.tint(const Color(0xFF003F7D)),
      stand = p.tint(const Color(0xFF1B90FF)),
      door = setup.style(RoomPart.door).colour ?? p.tint(const Color(0xFF6DB8FF)),
      pebble = p.tint(const Color(0xFF69A0D4)),
      pebbleLight = p.tint(const Color(0xFF8DB9E2)),
      fish = [p.tint(const Color(0xFF66B5FF)), p.tint(const Color(0xFF40A2FF)), p.tint(const Color(0xFFBFE0FF))],
      fishTail = p.tint(const Color(0xFF0083FF)),
      soft = p.soft,
      deep = p.deep;

  final Color wall;
  final WallPattern pattern;
  final Color floor;
  final FloorPattern floorPattern;

  /// The window in the back wall.
  final RoomStyle window;

  /// Planks and a rounded top instead of the smooth door.
  final bool woodDoor;

  /// A deeper shade of a chosen floor colour, for specks and shadows.
  static Color? _shade(Color? c) {
    if (c == null) return null;
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - 0.16).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation + 0.1).clamp(0.0, 1.0))
        .toColor();
  }

  final Color floorShade;

  /// Shadows under things: a soft, nearly neutral grey that sits well on
  /// any floor or rug, unlike a blue one.
  final Color shadow = const Color(0x2E1A2238);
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
  _Room(this.canvas, this.c, this.t, [this.hueShift = 0]);

  final Canvas canvas;
  final RoomColors c;
  final double t;

  /// How far the theme turns Ocean Blue, for recolouring themed sprites.
  final double hueShift;

  /// The wallpaper's pattern, in soft white over the wall colour.
  void wallpaper(double l, double r, double top) {
    final x0 = (l / 24).floor() * 24.0;
    switch (c.pattern) {
      case WallPattern.stripes:
        final stripe = _p(Colors.white.withValues(alpha: 0.14));
        for (var x = (l / 28).floor() * 28.0; x < r; x += 28) {
          canvas.drawRect(Rect.fromLTRB(x, top, x + 12, 361), stripe);
        }
      case WallPattern.bubbles:
        final dot = _p(Colors.white.withValues(alpha: 0.2));
        final ring = _stroke(Colors.white.withValues(alpha: 0.24), 1.4);
        var row = 0;
        for (var y = (top / 26).floor() * 26.0; y < 300; y += 26, row++) {
          for (var x = x0 + (row.isOdd ? 12 : 0); x < r; x += 24) {
            if ((x / 24).round().isEven) {
              canvas.drawCircle(Offset(x, y), 3.2, dot);
            } else {
              canvas.drawCircle(Offset(x, y), 5, ring);
            }
          }
        }
      case WallPattern.waves:
        final wave = _stroke(Colors.white.withValues(alpha: 0.4), 2.4);
        for (var y = (top / 22).floor() * 22.0; y < 300; y += 22) {
          final path = Path()..moveTo(x0, y);
          for (var x = x0; x < r; x += 24) {
            path
              ..quadraticBezierTo(x + 6, y - 4, x + 12, y)
              ..quadraticBezierTo(x + 18, y + 4, x + 24, y);
          }
          canvas.drawPath(path, wave);
        }
      case WallPattern.scales:
        final scale = _stroke(Colors.white.withValues(alpha: 0.45), 1.5);
        var row = 0;
        for (var y = (top / 12).floor() * 12.0; y < 300; y += 12, row++) {
          for (var x = x0 + (row.isOdd ? 10 : 0); x < r; x += 20) {
            canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: 10), 0.15, math.pi - 0.3, false, scale);
          }
        }
      case WallPattern.gingham:
        final band = _p(Colors.white.withValues(alpha: 0.24));
        for (var x = x0; x < r; x += 24) {
          canvas.drawRect(Rect.fromLTRB(x, top, x + 10, 361), band);
        }
        for (var y = (top / 24).floor() * 24.0; y < 361; y += 24) {
          canvas.drawRect(Rect.fromLTRB(l, y, r, y + 10), band);
        }
      case WallPattern.dots:
        final dot = _p(Colors.white.withValues(alpha: 0.45));
        var row = 0;
        for (var y = (top / 22).floor() * 22.0; y < 300; y += 22, row++) {
          for (var x = x0 + (row.isOdd ? 11 : 0); x < r + 22; x += 22) {
            canvas.drawCircle(Offset(x, y), 3.6, dot);
          }
        }
      case WallPattern.hearts:
        final heart = _p(Colors.white.withValues(alpha: 0.5));
        var row = 0;
        for (var y = (top / 30).floor() * 30.0; y < 300; y += 30, row++) {
          for (var x = (l / 30).floor() * 30.0 + (row.isOdd ? 15 : 0); x < r + 30; x += 30) {
            canvas.drawPath(heartPath(Offset(x, y), 5.2), heart);
          }
        }
      case WallPattern.clouds:
        final puff = _p(Colors.white.withValues(alpha: 0.55));
        var row = 0;
        for (var y = (top / 56).floor() * 56.0 + 20; y < 300; y += 56, row++) {
          for (var x = (l / 84).floor() * 84.0 + (row.isOdd ? 42 : 0); x < r + 84; x += 84) {
            canvas.drawPath(
              Path()
                ..addRRect(RRect.fromLTRBR(x - 18, y - 2, x + 18, y + 8, const Radius.circular(5)))
                ..addOval(Rect.fromCircle(center: Offset(x - 7, y - 1), radius: 7))
                ..addOval(Rect.fromCircle(center: Offset(x + 5, y - 3), radius: 9)),
              puff,
            );
          }
        }
      case WallPattern.kelp:
        final strand = _stroke(Colors.white.withValues(alpha: 0.42), 2.6);
        final leaf = _p(Colors.white.withValues(alpha: 0.36));
        for (var x = (l / 36).floor() * 36.0; x < r + 36; x += 36) {
          final path = Path()..moveTo(x, 300);
          for (var y = 300.0; y > top; y -= 24) {
            path
              ..quadraticBezierTo(x + 7, y - 6, x, y - 12)
              ..quadraticBezierTo(x - 7, y - 18, x, y - 24);
          }
          canvas.drawPath(path, strand);
          var k = 0;
          for (var y = 290.0; y > top; y -= 24, k++) {
            final side = k.isEven ? 1.0 : -1.0;
            canvas.save();
            canvas.translate(x + side * 7, y);
            canvas.rotate(-side * 0.5);
            canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 12, height: 5), leaf);
            canvas.restore();
          }
        }
      case WallPattern.diamonds:
        final fill = _p(Colors.white.withValues(alpha: 0.3));
        final stitch = _p(Colors.white.withValues(alpha: 0.6));
        const w = 28.0, h = 36.0;
        for (var y = (top / h).floor() * h; y < 300 + h; y += h) {
          for (var x = (l / w).floor() * w; x < r + w; x += w) {
            canvas.drawPath(
              Path()
                ..moveTo(x, y - h / 2)
                ..lineTo(x + w / 2, y)
                ..lineTo(x, y + h / 2)
                ..lineTo(x - w / 2, y)
                ..close(),
              fill,
            );
            canvas.drawCircle(Offset(x + w / 2, y + h / 2), 1.6, stitch);
          }
        }
      case WallPattern.planks:
        const brown = Color(0xFF7A5232);
        final seam = _stroke(Color.lerp(c.wall, brown, 0.3)!, 1.6);
        final nail = _p(Color.lerp(c.wall, brown, 0.45)!);
        final tone = _p(Colors.white.withValues(alpha: 0.14));
        for (var x = (l / 26).floor() * 26.0; x < r + 26; x += 26) {
          final n = (x / 26).round();
          if (n.isEven) canvas.drawRect(Rect.fromLTRB(x, top, x + 26, 361), tone);
          canvas.drawLine(Offset(x, top), Offset(x, 361), seam);
          // A joint across each board, staggered, with two nails.
          final joint = 70 + (n % 3) * 66.0;
          canvas.drawLine(Offset(x, joint), Offset(x + 26, joint), seam);
          canvas.drawCircle(Offset(x + 6, joint - 5), 1.1, nail);
          canvas.drawCircle(Offset(x + 20, joint - 5), 1.1, nail);
        }
      case WallPattern.stars:
        // A fixed scatter of stars that twinkle slowly.
        var seed = 11;
        double next() {
          seed = (seed * 1103515245 + 12345) & 0x7fffffff;
          return seed / 0x7fffffff;
        }
        for (var i = 0; i < 70; i++) {
          final at = Offset(l + next() * (r - l), top + next() * (300 - top));
          final size = 0.8 + next() * 2.2;
          final glow = 0.45 + 0.35 * math.sin(t * 1.3 + i);
          final paint = _p(Colors.white.withValues(alpha: glow));
          if (size < 1.8) {
            canvas.drawCircle(at, size * 0.6, paint);
          } else {
            canvas.drawPath(_star(at, size * 1.6), paint);
          }
        }
    }
  }

  /// A four-pointed twinkle.
  Path _star(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();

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

  /// Sand specks and a pebble, so the floor isn't bare.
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

  /// The window in the back wall, with the sea outside.
  void window() {
    switch (c.window) {
      case RoomStyle.archWindow:
        _glass(
          _archGlass,
          bars: [
            Path()
              ..moveTo(180, 36)
              ..lineTo(180, 150),
            Path()
              ..moveTo(142, 104)
              ..lineTo(218, 104),
          ],
        );
        _sill(134, 226, 150);
      case RoomStyle.pictureWindow:
        _glass(
          _pictureGlass,
          bars: [
            Path()
              ..moveTo(157.3, 48)
              ..lineTo(157.3, 140),
            Path()
              ..moveTo(202.7, 48)
              ..lineTo(202.7, 140),
          ],
        );
        _sill(104, 256, 140);
      case RoomStyle.twinPortholes:
        for (final x in const [138.0, 222.0]) {
          final centre = Offset(x, 96);
          _glass(Path()..addOval(Rect.fromCircle(center: centre, radius: 34)));
          for (var k = 0; k < 4; k++) {
            final a = k * math.pi / 2;
            canvas.drawCircle(centre + Offset(math.cos(a), math.sin(a)) * 34.5, 1.8, _p(c.rivet));
          }
        }
      case RoomStyle.starWindow:
        _glass(_starGlass);
      case RoomStyle.heartWindow:
        _glass(_heartGlass);
      case RoomStyle.flowerWindow:
        const centre = Offset(180, 94);
        _glass(_flowerGlass);
        final bar = _stroke(Colors.white, 4);
        canvas.drawCircle(centre, 14, bar);
        for (var k = 0; k < 8; k++) {
          final d = Offset(math.cos(k * math.pi / 4), math.sin(k * math.pi / 4));
          canvas.drawLine(centre + d * 14, centre + d * 37, bar);
        }
      default:
        porthole();
    }
  }

  static final _archGlass = Path()
    ..moveTo(142, 150)
    ..lineTo(142, 74)
    ..arcToPoint(const Offset(218, 74), radius: const Radius.circular(38))
    ..lineTo(218, 150)
    ..close();

  static final _pictureGlass = Path()..addRRect(RRect.fromLTRBR(112, 48, 248, 140, const Radius.circular(14)));

  static final _starGlass = () {
    final star = Path();
    for (var k = 0; k < 10; k++) {
      final a = -math.pi / 2 + k * math.pi / 5;
      final rad = k.isEven ? 60.0 : 30.0;
      final at = const Offset(180, 100) + Offset(rad * math.cos(a), rad * math.sin(a));
      k == 0 ? star.moveTo(at.dx, at.dy) : star.lineTo(at.dx, at.dy);
    }
    return star..close();
  }();

  static final _heartGlass = heartPath(const Offset(180, 98), 56);

  static final _flowerGlass = () {
    const centre = Offset(180, 94);
    var flower = Path()..addOval(Rect.fromCircle(center: centre, radius: 38));
    for (var k = 0; k < 8; k++) {
      final d = Offset(math.cos(k * math.pi / 4 + math.pi / 8), math.sin(k * math.pi / 4 + math.pi / 8));
      flower = Path.combine(
        PathOperation.union,
        flower,
        Path()..addOval(Rect.fromCircle(center: centre + d * 38, radius: 17)),
      );
    }
    return flower;
  }();

  /// Glass in [shape] with the sea behind it: light slanting through,
  /// fish crossing and bubbles rising, in a white frame with [bars].
  void _glass(Path shape, {List<Path> bars = const []}) {
    final b = shape.getBounds();
    canvas.drawPath(shape, Paint()..shader = ui.Gradient.linear(b.topLeft, b.bottomRight, [c.waterDeep, c.water]));
    canvas.save();
    canvas.clipPath(shape);
    final shimmer = 0.85 + 0.15 * math.sin(t * 1.1);
    // Two light bands, sized to the window.
    final k = b.shortestSide / 100;
    canvas.save();
    canvas.translate(b.center.dx, b.center.dy);
    canvas.rotate(-0.86);
    for (final (dx, w, a) in const [(-16.0, 13.0, 0.4), (8.0, 19.0, 0.5)]) {
      canvas.drawRect(Rect.fromLTWH(dx * k, -200, w * k, 400), _p(Colors.white.withValues(alpha: a * shimmer)));
    }
    canvas.restore();
    final span = b.width + 40;
    for (final (i, (v, speed, size)) in const [
      (0.3, 7.0, 1.0),
      (0.35, 7.0, 1.0),
      (0.52, 4.5, 1.0),
      (0.57, 4.5, 0.55),
      (0.66, 5.5, 1.0),
      (0.8, 3.2, 0.75),
    ].indexed) {
      final x = b.left - 20 + ((t * speed + i * 37 + (i == 1 ? 9 : 0)) % span);
      _fish(Offset(x, b.top + b.height * v + math.sin(t * 1.8 + i) * 1.4), size, c.fish[i % 3]);
    }
    for (var i = 0; i < 3; i++) {
      final rise = (t * 9 + i * 33) % (b.height + 10);
      canvas.drawCircle(
        Offset(b.center.dx - 18 + i * 18 + math.sin(t + i) * 3, b.bottom + 4 - rise),
        1.2 + i * 0.4,
        _stroke(Colors.white.withValues(alpha: 0.6), 0.7),
      );
    }
    // A soft shine on the glass.
    canvas.drawPath(
      Path()
        ..moveTo(b.left + b.width * 0.2, b.top + b.height * 0.5)
        ..quadraticBezierTo(
          b.left + b.width * 0.2,
          b.top + b.height * 0.22,
          b.left + b.width * 0.44,
          b.top + b.height * 0.16,
        ),
      _stroke(Colors.white.withValues(alpha: 0.35), 3),
    );
    canvas.restore();
    canvas.drawPath(shape, _stroke(Colors.white, 7.3));
    for (final bar in bars) {
      canvas.drawPath(bar, _stroke(Colors.white, 4.6));
    }
  }

  /// A white sill under a window, from [l] to [r] at height [y].
  void _sill(double l, double r, double y) {
    canvas.drawRRect(RRect.fromLTRBR(l, y + 3, r, y + 10, const Radius.circular(3.5)), _p(c.shadow));
    canvas.drawRRect(RRect.fromLTRBR(l, y - 1, r, y + 7, const Radius.circular(4)), _white);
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
    final panel = RRect.fromLTRBR(265, 193, 335, 304, const Radius.circular(20));
    canvas.drawRRect(panel, _p(c.door));
    if (c.woodDoor) {
      // Planks, with the grain a shade darker.
      canvas.save();
      canvas.clipRRect(panel);
      final grain = _stroke(Color.lerp(c.door, Colors.black, 0.18)!, 1.6);
      for (var x = 279.0; x < 335; x += 14) {
        canvas.drawLine(Offset(x, 193), Offset(x, 304), grain);
      }
      canvas.restore();
    }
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

  void floor(double l, double r, double bottom) {
    final w = math.max(491.0, (r - l) * 1.36);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(178.5, 314), width: w, height: 82),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 273), const Offset(0, 312), [
          Color.lerp(c.floor, Colors.white, 0.3)!,
          c.floor,
        ]),
    );
    // Below the curve the floor carries on to the bottom of the screen.
    final end = math.max(bottom, 450.0);
    canvas.drawRect(Rect.fromLTRB(l, 313, r, end), _p(c.floor));
    if (c.floorPattern == FloorPattern.plain) return;
    canvas.save();
    canvas.clipPath(
      Path()
        ..addOval(Rect.fromCenter(center: const Offset(178.5, 314), width: w, height: 82))
        ..addRect(Rect.fromLTRB(l, 313, r, end)),
    );
    switch (c.floorPattern) {
      case FloorPattern.checker:
        _checkerFloor(l, r, end);
      case FloorPattern.rainbow:
        _rainbowFloor(l, r, end);
      case FloorPattern.galaxy:
        _nebulae(end);
        _floorSprinkles(l, r, end, stars: true);
      case FloorPattern.stars:
        _floorSprinkles(l, r, end, stars: true);
      case FloorPattern.dots:
        _floorSprinkles(l, r, end, stars: false);
      case FloorPattern.planks:
        _plankFloor(l, r, end);
      case FloorPattern.tiles:
        _tileFloor(l, r, end);
      case FloorPattern.pebbles:
        _pebbleFloor(l, r, end);
      case FloorPattern.hearts:
        _heartFloor(l, r, end);
      case FloorPattern.ripples:
        _rippleFloor(l, r, end);
      case FloorPattern.plain:
        break;
    }
    canvas.restore();
  }

  // Floor patterns are in perspective: rows start at the back wall and each
  // is further from the last than the one before, so the pattern is packed
  // close at the back and spreads out towards the bottom of the screen.
  static const _vanish = Offset(180, 200);
  static const _floorBack = 278.0;

  /// The rows' edges, from the back wall to [end].
  List<double> _rows(double end, {double first = 5, double grow = 1.22}) {
    final rows = [_floorBack];
    var gap = first;
    while (rows.last < end) {
      rows.add(rows.last + gap);
      gap *= grow;
    }
    return rows;
  }

  /// How big things look at height [y]: 1 at the back wall's foot.
  double _depth(double y) => (y - _vanish.dy) / (313 - _vanish.dy);

  void _checkerFloor(double l, double r, double end) {
    final tile = _p(Color.lerp(c.floor, const Color(0xFFFFB98A), 0.55)!);
    const cell = 22.0;
    final rows = _rows(end, first: 6, grow: 1.28);
    double x(double i, double y) => _vanish.dx + (i * cell - cell / 2) * _depth(y);
    for (var k = 0; k + 1 < rows.length; k++) {
      final y0 = rows[k], y1 = rows[k + 1];
      for (var i = -40; i < 40; i++) {
        if ((i + k).isOdd) continue;
        if (x(i + 1.0, y1) < l || x(i.toDouble(), y1) > r) continue;
        canvas.drawPath(
          Path()
            ..moveTo(x(i.toDouble(), y0), y0)
            ..lineTo(x(i + 1.0, y0), y0)
            ..lineTo(x(i + 1.0, y1), y1)
            ..lineTo(x(i.toDouble(), y1), y1)
            ..close(),
          tile,
        );
      }
    }
  }

  /// Boards running back to the wall, a lighter one every other, with their
  /// ends staggered.
  void _plankFloor(double l, double r, double end) {
    final seam = _stroke(Color.lerp(c.floor, const Color(0xFF7A5232), 0.3)!, 1.3);
    final tone = _p(Colors.white.withValues(alpha: 0.16));
    const board = 30.0;
    double x(double i, double y) => _vanish.dx + (i * board - board / 2) * _depth(y);
    const back = 268.0;
    for (var i = -30; i < 30; i++) {
      final a = i.toDouble(), b = i + 1.0;
      if (i.isEven) {
        canvas.drawPath(
          Path()
            ..moveTo(x(a, back), back)
            ..lineTo(x(b, back), back)
            ..lineTo(x(b, end), end)
            ..lineTo(x(a, end), end)
            ..close(),
          tone,
        );
      }
      canvas.drawLine(Offset(x(a, back), back), Offset(x(a, end), end), seam);
    }
    final rows = _rows(end, first: 9, grow: 1.32);
    for (var k = 1; k < rows.length; k++) {
      final y = rows[k];
      for (var i = -30; i < 30; i++) {
        if ((i + k) % 3 != 0) continue;
        canvas.drawLine(Offset(x(i.toDouble(), y), y), Offset(x(i + 1.0, y), y), seam);
      }
    }
  }

  /// Square tiles with white grout, every other one a little lighter.
  void _tileFloor(double l, double r, double end) {
    const cell = 26.0;
    double x(double i, double y) => _vanish.dx + (i * cell - cell / 2) * _depth(y);
    final rows = _rows(end, first: 7, grow: 1.28);
    final light = _p(Colors.white.withValues(alpha: 0.18));
    for (var k = 0; k + 1 < rows.length; k++) {
      final y0 = rows[k], y1 = rows[k + 1];
      for (var i = -40; i < 40; i++) {
        if ((i + k).isOdd) continue;
        canvas.drawPath(
          Path()
            ..moveTo(x(i.toDouble(), y0), y0)
            ..lineTo(x(i + 1.0, y0), y0)
            ..lineTo(x(i + 1.0, y1), y1)
            ..lineTo(x(i.toDouble(), y1), y1)
            ..close(),
          light,
        );
      }
    }
    final grout = _stroke(Colors.white.withValues(alpha: 0.8), 1.4);
    for (var i = -40; i < 40; i++) {
      canvas.drawLine(Offset(x(i.toDouble(), 268), 268), Offset(x(i.toDouble(), end), end), grout);
    }
    for (final y in rows) {
      canvas.drawLine(Offset(l, y), Offset(r, y), grout);
    }
  }

  /// Smooth round stones, packed close at the back.
  void _pebbleFloor(double l, double r, double end) {
    const stones = [Color(0xFFCAD3E0), Color(0xFFD9DEE8), Color(0xFFBCC8D8), Color(0xFFE5DED3), Color(0xFFD2C9BE)];
    var seed = 41;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    final rows = _rows(end, first: 6, grow: 1.2);
    for (var k = 0; k + 1 < rows.length; k++) {
      final y = (rows[k] + rows[k + 1]) / 2;
      final d = _depth(y);
      final step = 17.0 * d;
      final shift = k.isOdd ? step / 2 : 0.0;
      for (var x = (l / step).floor() * step - step + shift; x < r + step; x += step) {
        final at = Offset(x + (next() - 0.5) * step * 0.3, y + (next() - 0.5) * (rows[k + 1] - rows[k]) * 0.3);
        final w = (12 + next() * 5) * d, h = w * (0.5 + next() * 0.12);
        final colour = stones[(next() * stones.length).floor() % stones.length];
        canvas.drawOval(
          Rect.fromCenter(center: at + Offset(0, h * 0.18), width: w, height: h),
          _p(Color.lerp(colour, const Color(0xFF3A4660), 0.16)!),
        );
        canvas.drawOval(Rect.fromCenter(center: at, width: w, height: h), _p(colour));
        canvas.drawOval(
          Rect.fromCenter(center: at + Offset(-w * 0.16, -h * 0.18), width: w * 0.34, height: h * 0.26),
          _p(Colors.white.withValues(alpha: 0.45)),
        );
      }
    }
  }

  /// Little hearts in rows, flattened by the perspective.
  void _heartFloor(double l, double r, double end) {
    final heart = _p(const Color(0xFFFF8FB1).withValues(alpha: 0.6));
    final rows = _rows(end, first: 8, grow: 1.24);
    for (var k = 0; k + 1 < rows.length; k++) {
      final y = rows[k];
      final d = _depth(y);
      final step = 24.0 * d;
      final shift = k.isOdd ? step / 2 : 0.0;
      for (var x = (l / step).floor() * step - step + shift; x < r + step; x += step) {
        canvas.save();
        canvas.translate(x, y);
        canvas.scale(1, 0.62);
        canvas.drawPath(heartPath(Offset.zero, 4.4 * d), heart);
        canvas.restore();
      }
    }
  }

  /// Soft wavy lines, like ripples in the sand.
  void _rippleFloor(double l, double r, double end) {
    final rows = _rows(end, first: 8, grow: 1.26);
    for (var k = 0; k < rows.length; k++) {
      final y = rows[k];
      final d = _depth(y);
      final len = 26 * d, amp = 2.4 * d;
      final path = Path();
      var x = (l / len).floor() * len - len - (k.isOdd ? len / 2 : 0);
      path.moveTo(x, y);
      for (; x < r + len; x += len) {
        path
          ..quadraticBezierTo(x + len / 4, y - amp, x + len / 2, y)
          ..quadraticBezierTo(x + len * 3 / 4, y + amp, x + len, y);
      }
      canvas.drawPath(path, _stroke(Colors.white.withValues(alpha: 0.75), 1.2 + 0.6 * d));
    }
  }

  void _rainbowFloor(double l, double r, double end) {
    const bands = [
      Color(0xFFFFD9D9),
      Color(0xFFFFE6C2),
      Color(0xFFFFF6C2),
      Color(0xFFD6F5D0),
      Color(0xFFCDEBFF),
      Color(0xFFE3D9FF),
    ];
    final rows = _rows(end, first: 7, grow: 1.3);
    for (var k = 0; k + 1 < rows.length; k++) {
      // Gently curved bands, like ripples in sand.
      final y0 = rows[k], y1 = rows[k + 1];
      final bow = 6 * _depth(y0);
      canvas.drawPath(
        Path()
          ..moveTo(l, y0 + bow)
          ..quadraticBezierTo(180, y0 - bow, r, y0 + bow)
          ..lineTo(r, y1 + bow * 1.3)
          ..quadraticBezierTo(180, y1 - bow * 1.3, l, y1 + bow * 1.3)
          ..close(),
        _p(bands[k % bands.length]),
      );
    }
  }

  void _nebulae(double end) {
    final clouds = [
      (const Offset(70, 330), 70.0, const Color(0xFFFF7BC4)),
      (const Offset(270, 380), 110.0, const Color(0xFF4FD3E0)),
      (const Offset(120, 520), 160.0, const Color(0xFF9B7CFF)),
      (const Offset(300, 640), 190.0, const Color(0xFFFF7BC4)),
    ];
    for (final (at, radius, colour) in clouds) {
      if (at.dy - radius > end) continue;
      canvas.drawCircle(
        at,
        radius,
        Paint()..shader = ui.Gradient.radial(at, radius, [colour.withValues(alpha: 0.38), colour.withValues(alpha: 0)]),
      );
    }
  }

  /// Twinkling stars, or candy-coloured dots, scattered in perspective.
  void _floorSprinkles(double l, double r, double end, {required bool stars}) {
    const candy = [Color(0xFFFF8FB8), Color(0xFF7ED9B5), Color(0xFFFFD166), Color(0xFFB59CFF), Color(0xFF7CC4FF)];
    var seed = stars ? 23 : 31;
    double next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    }

    final rows = _rows(end, first: stars ? 5 : 7, grow: 1.2);
    for (var k = 0; k + 1 < rows.length; k++) {
      final y = rows[k];
      final d = _depth(y);
      final step = (stars ? 15.0 : 20.0) * d;
      final shift = k.isOdd ? step / 2 : 0.0;
      for (var x = l - step + shift; x < r + step; x += step) {
        final jitter = stars ? Offset((next() - 0.5) * step, (next() - 0.5) * (rows[k + 1] - y)) : Offset.zero;
        final at = Offset(x, y) + jitter;
        if (stars) {
          if (next() > 0.55) continue;
          final size = (0.8 + next() * 1.6) * d;
          final glow = 0.4 + 0.35 * math.sin(t * 1.3 + x * 0.1 + k);
          final colour = next() < 0.25 ? const Color(0xFFFFE08A) : Colors.white;
          final paint = _p(colour.withValues(alpha: glow));
          if (size < 1.6 * d) {
            canvas.drawCircle(at, size * 0.6, paint);
          } else {
            canvas.drawPath(_star(at, size * 1.7), paint);
          }
        } else {
          canvas.drawCircle(at, 2.3 * d, _p(candy[(x / step).floor().abs() % candy.length].withValues(alpha: 0.75)));
        }
      }
    }
  }

  void buddyShadow() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(251.5, 304), width: 40, height: 12), _p(c.shadow));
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

  /// One piece of furniture, standing on [at]: its [sprite] if there is
  /// one, else drawn from code. The moving bits (clock hands, sparkles, the
  /// portrait's axolotl) are drawn on top either way, unless [staticOnly].
  /// One piece where it stands, in its colour, outlined if [chosen], with
  /// the axolotl asleep in it if it's a bed and [sleeper] is given.
  void piece(
    Placed p, {
    AxoMorph morph = AxoMorph.mist,
    AxoOutfit outfit = AxoOutfit.none,
    ui.Image? sprite,
    bool chosen = false,
    (AxoMorph, AxoOutfit, double)? sleeper,
  }) {
    // A tint colours the furniture only. Whoever's resting in it keeps
    // their own colour, and a bed's z's and the shadow far below a floating
    // one aren't cut off at the edge of the tinted layer.
    final tint = p.colour == 0
        ? null
        : (Paint()..colorFilter = ColorFilter.matrix(lookMatrix(hue: pieceHue(p.colour))));
    if (p.furniture.isBed) {
      final below = p.furniture.floats ? 300 - p.at.dy : null;
      canvas.save();
      canvas.translate(p.at.dx, p.at.dy);
      if (tint == null) {
        _bed(p.furniture, sleeper, floorBelow: below);
      } else {
        canvas.saveLayer(p.furniture.box.inflate(3), tint);
        _bedPass = _BedPass.bed;
        _bed(p.furniture, sleeper, floorBelow: below);
        canvas.restore();
        _bedPass = _BedPass.sleeper;
        _bed(p.furniture, sleeper, floorBelow: below);
        _bedPass = _BedPass.all;
      }
      canvas.restore();
    } else {
      if (tint != null) canvas.saveLayer(p.bounds.inflate(3), tint);
      furniture(p.furniture, p.at, morph: morph, outfit: outfit, sprite: sprite);
      if (tint != null) canvas.restore();
      if (sleeper != null) {
        canvas.save();
        canvas.translate(p.at.dx, p.at.dy);
        _napper(p.furniture, sleeper);
        canvas.restore();
      }
    }
    if (chosen) {
      final box = RRect.fromRectAndRadius(p.bounds.inflate(5), const Radius.circular(10));
      canvas.drawRRect(box, _p(Colors.white.withValues(alpha: 0.18)));
      canvas.drawRRect(box, _stroke(Colors.white, 1.6));
    }
  }

  void furniture(
    Furniture f,
    Offset at, {
    AxoMorph morph = AxoMorph.mist,
    AxoOutfit outfit = AxoOutfit.none,
    ui.Image? sprite,
    bool staticOnly = false,
  }) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    if (sprite != null) {
      _sprite(f, sprite);
    } else {
      _drawn(f);
    }
    if (!staticOnly) _overlay(f, morph, outfit);
    canvas.restore();
  }

  void _sprite(Furniture f, ui.Image image) {
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;
    if (f.themed && hueShift != 0) {
      paint.colorFilter = ColorFilter.matrix(lookMatrix(brightness: 1, contrast: 1, saturation: 1, hue: hueShift));
    }
    canvas.save();
    if (f == Furniture.seaweed) {
      // Sway from the base: the top moves, the roots stay put.
      final k = 0.07 * math.sin(t * 1.4);
      final base = f.box.bottom - 6;
      canvas.transform(Float64List.fromList([1, 0, 0, 0, k, 1, 0, 0, 0, 0, 1, 0, -k * base, 0, 0, 1]));
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      f.box,
      paint,
    );
    canvas.restore();
  }

  void _overlay(Furniture f, AxoMorph morph, AxoOutfit outfit) {
    switch (f) {
      case Furniture.chest:
        _chestSparkles();
      case Furniture.clock:
        _clockHands();
      case Furniture.portrait:
        _portraitAxo(morph, outfit);
      case Furniture.fishBowl:
        _bowlFish();
      default:
        break;
    }
  }

  void _drawn(Furniture f) {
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
        _portraitFrame();
      case Furniture.clock:
        _clockFace();
      case Furniture.stripeRug:
        _stripeRug();
      case Furniture.shellRug:
        _shellRug();
      case Furniture.cloudSofa:
        _cloudSofa();
      case Furniture.hammock:
        _hammock();
      case Furniture.plantPot:
        _plantPot();
      case Furniture.floorLamp:
        _jellyLamp();
      case Furniture.sandcastle:
        _sandcastle();
      case Furniture.bubbleJar:
        _bubbleJar();
      case Furniture.shellMirror:
        _shellMirror();
      case Furniture.starPoster:
        _starPoster();
      case Furniture.wallPlant:
        _wallPlant();
      case Furniture.starRug:
        _starRug();
      case Furniture.wavePainting:
        _wavePainting();
      case Furniture.wallStarfish:
        _wallStarfish();
      case Furniture.moonLight:
        _moonLight();
      case Furniture.anchorSign:
        _anchorSign();
      case Furniture.puffPillow:
      case Furniture.heartPillow:
      case Furniture.starPillow:
      case Furniture.shellPillow:
        _cushion(f);
      case Furniture.clamBed:
      case Furniture.cloudBed:
      case Furniture.starBed:
      case Furniture.bubbleBed:
        _bed(f, null);
      case Furniture.scallop:
        _scallop();
      case Furniture.starfish:
        _starfish();
      case Furniture.conch:
        _conch();
      case Furniture.sandDollar:
        _sandDollar();
      case Furniture.pouf:
        _pouf();
      case Furniture.fishBowl:
        _fishBowl();
      case Furniture.lighthouseLamp:
        _lighthouse();
      case Furniture.teaTable:
        _teaTable();
      case Furniture.octopusPlush:
        _octopus();
      case Furniture.pearlLamp:
        _pearlLamp();
      case Furniture.shellGarland:
        _shellGarland();
      case Furniture.lifeRing:
        _lifeRing();
      case Furniture.bubbleRug:
        _bubbleRug();
    }
  }

  // The pieces below are drawn around (0, 0): seats and floor pieces stand
  // with their base near y = 44 / 6, wall pieces hang centred, rugs lie flat.

  void _eggChair() {
    // From the prototype: centre (68, 250) in room units.
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 50), width: 74, height: 11), _p(c.shadow));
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
    canvas.drawArc(outer.deflate(5), 3.55, 0.75, false, _stroke(Colors.white.withValues(alpha: 0.4), 3));
  }

  /// A cushion, propped up and leaning a little, around (0, 0).
  void _cushion(Furniture f) {
    canvas.save();
    canvas.rotate(-0.25);
    switch (f) {
      case Furniture.heartPillow:
        final heart = Path()
          ..moveTo(0, 12)
          ..cubicTo(-20, 0, -15, -15, -6, -12)
          ..cubicTo(-3, -11, -1, -9, 0, -6)
          ..cubicTo(1, -9, 3, -11, 6, -12)
          ..cubicTo(15, -15, 20, 0, 0, 12)
          ..close();
        canvas.drawPath(heart, _p(const Color(0xFFFF9EC4)));
        canvas.drawPath(heart, _stroke(const Color(0xFFFF7BAF), 1.2));
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(-7, -6), width: 6, height: 4),
          _p(Colors.white.withValues(alpha: 0.55)),
        );
      case Furniture.starPillow:
        final star = Path();
        for (var k = 0; k < 10; k++) {
          final a = -math.pi / 2 + k * math.pi / 5;
          final rad = k.isEven ? 15.0 : 7.5;
          final at = Offset(rad * math.cos(a), rad * math.sin(a) + 1);
          k == 0 ? star.moveTo(at.dx, at.dy) : star.lineTo(at.dx, at.dy);
        }
        star.close();
        final soft = Paint()
          ..color = const Color(0xFFFFD66B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(star, soft);
        canvas.drawPath(star, _p(const Color(0xFFFFD66B)));
        canvas.drawCircle(const Offset(-3, -2), 2.2, _p(Colors.white.withValues(alpha: 0.6)));
      case Furniture.shellPillow:
        final shell = Path()..moveTo(-14, 9);
        const n = 6;
        for (var k = 0; k < n; k++) {
          final a0 = math.pi + k * math.pi / n, a1 = math.pi + (k + 1) * math.pi / n, am = (a0 + a1) / 2;
          shell.quadraticBezierTo(17 * math.cos(am), 9 + 17 * math.sin(am), 14 * math.cos(a1), 9 + 14 * math.sin(a1));
        }
        shell.close();
        canvas.drawPath(shell, _p(const Color(0xFFFFC7AE)));
        for (var k = 1; k < n; k++) {
          final a = math.pi + k * math.pi / n;
          canvas.drawLine(
            const Offset(0, 9),
            Offset(12 * math.cos(a), 9 + 12 * math.sin(a)),
            _stroke(const Color(0xFFF79F80), 1.2),
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(0, 10), width: 10, height: 4),
            const Radius.circular(2),
          ),
          _p(const Color(0xFFF79F80)),
        );
      default:
        // The puff cushion, first drawn tucked into the egg chair.
        final pillow = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 25, height: 18),
          const Radius.circular(9),
        );
        canvas.drawRRect(pillow, _white);
        canvas.drawRRect(pillow.deflate(3.5), _stroke(c.rivet, 1.2));
        canvas.drawCircle(Offset.zero, 1.6, _p(c.soft));
    }
    canvas.restore();
  }

  // Beds are drawn in two layers, so the axolotl can lie between the
  // mattress and the blanket: head on the pillow at the left, tail tip out
  // of the end.
  /// Which part of a bed is being drawn. A tinted bed is drawn in two
  /// goes, the bed inside the tint and its sleeper outside it.
  _BedPass _bedPass = _BedPass.all;

  /// Around the parts of a bed that are the bed itself: drawn nowhere when
  /// only the sleeper is wanted. Every [_hideBed] needs its [_showBed].
  void _hideBed() {
    if (_bedPass != _BedPass.sleeper) return;
    canvas.save();
    canvas.clipRect(Rect.zero);
  }

  void _showBed() {
    if (_bedPass == _BedPass.sleeper) canvas.restore();
  }

  /// The sleeper, under the blanket [cover]: on its own, it's cut away
  /// where the blanket lies over it.
  void _tuckedIn((AxoMorph, AxoOutfit, double)? sleeper, Path cover) {
    if (sleeper == null || _bedPass == _BedPass.bed) return;
    if (_bedPass == _BedPass.all) return _sleeper(sleeper);
    canvas.save();
    canvas.clipPath(
      Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(-200, -200, 200, 200)), cover),
    );
    _sleeper(sleeper);
    canvas.restore();
  }

  void _bed(Furniture f, (AxoMorph, AxoOutfit, double)? sleeper, {double? floorBelow}) {
    if (f == Furniture.bubbleBed) return _bubbleBed(sleeper, floorBelow);
    _hideBed();
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 38), width: 128, height: 10), _p(c.shadow));
    final (frame, frameLight, blanket, blanketLight, pillow) = switch (f) {
      Furniture.cloudBed => (
        Colors.white,
        const Color(0xFFEAF2FF),
        const Color(0xFFB9DDFF),
        const Color(0xFFDDEFFF),
        const Color(0xFFFFF4C9),
      ),
      Furniture.starBed => (
        const Color(0xFF34407F),
        const Color(0xFF4A58A3),
        const Color(0xFF3D4C9C),
        const Color(0xFF5566B8),
        const Color(0xFFFFF1B8),
      ),
      _ => (
        const Color(0xFFFF9DBA),
        const Color(0xFFFFC2D4),
        const Color(0xFFFF86A9),
        const Color(0xFFFFB0C6),
        const Color(0xFFFFF4C9),
      ),
    };

    // Headboard.
    switch (f) {
      case Furniture.cloudBed:
        // A cloud with a soft blue edge, so it shows on a pale wall, and a
        // little moon.
        const puffs = [(-50.0, -14.0, 17.0), (-30.0, -20.0, 15.0), (-58.0, -30.0, 11.0), (-41.0, -33.0, 12.0)];
        for (final (x, y, r) in puffs) {
          canvas.drawCircle(Offset(x, y), r + 1.6, _p(_cloudEdge));
        }
        for (final (x, y, r) in puffs) {
          canvas.drawCircle(Offset(x, y), r, _p(frame));
        }
        final moon = Path()
          ..addOval(Rect.fromCircle(center: const Offset(-40, -27), radius: 7))
          ..addOval(Rect.fromCircle(center: const Offset(-36.5, -30), radius: 6))
          ..fillType = PathFillType.evenOdd;
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(-40, -27), radius: 7)));
        canvas.drawPath(moon, _p(const Color(0xFFFFD66B)));
        canvas.restore();
      case Furniture.starBed:
        final board = RRect.fromRectAndCorners(
          const Rect.fromLTRB(-66, -54, -22, 12),
          topLeft: const Radius.circular(22),
          topRight: const Radius.circular(22),
        );
        canvas.drawRRect(board, _p(frame));
        canvas.drawRRect(board.deflate(5), _stroke(frameLight, 2));
        canvas.drawPath(_fivePoint(const Offset(-44, -30), 7), _p(const Color(0xFFFFD66B)));
        canvas.drawPath(_fivePoint(const Offset(-54, -12), 3.5), _p(const Color(0xFFFFE9A6)));
        canvas.drawPath(_fivePoint(const Offset(-33, -10), 3), _p(const Color(0xFFFFE9A6)));
      default:
        // An open clam shell behind the pillow.
        const base = Offset(-40, 4);
        const rad = 40.0;
        final fan = Path()..moveTo(base.dx - rad, base.dy);
        const n = 6;
        for (var k = 0; k < n; k++) {
          final a0 = math.pi + k * math.pi / n, a1 = math.pi + (k + 1) * math.pi / n, am = (a0 + a1) / 2;
          fan.quadraticBezierTo(
            base.dx + (rad + 10) * math.cos(am),
            base.dy + (rad + 10) * math.sin(am),
            base.dx + rad * math.cos(a1),
            base.dy + rad * math.sin(a1),
          );
        }
        fan.close();
        canvas.drawPath(fan, _p(frameLight));
        for (var k = 1; k < n; k++) {
          final a = math.pi + k * math.pi / n;
          canvas.drawLine(base, base + Offset(rad * 0.9 * math.cos(a), rad * 0.9 * math.sin(a)), _stroke(frame, 2));
        }
    }

    // Base and mattress.
    if (f == Furniture.cloudBed) {
      const puffs = [(-50.0, 15.0), (-25.0, 16.0), (1.0, 15.0), (27.0, 16.0), (52.0, 14.0)];
      for (final (x, r) in puffs) {
        canvas.drawCircle(Offset(x, 22), r + 1.6, _p(_cloudEdge));
      }
      canvas.drawRect(const Rect.fromLTRB(-61.6, 14, 63.6, 37.6), _p(_cloudEdge));
      for (final (x, r) in puffs) {
        canvas.drawCircle(Offset(x, 22), r, _p(frame));
      }
      canvas.drawRect(const Rect.fromLTRB(-60, 14, 62, 36), _p(frame));
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(-58, 26, 60, 34), const Radius.circular(4)),
        _p(frameLight),
      );
    } else {
      final baseBox = RRect.fromRectAndRadius(const Rect.fromLTRB(-64, 8, 66, 34), const Radius.circular(9));
      canvas.drawRRect(baseBox, _p(frame));
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTRB(-60, 11, 62, 16), const Radius.circular(3)),
        _p(frameLight),
      );
      if (f == Furniture.starBed) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            const Rect.fromLTRB(54, -16, 68, 34),
            topLeft: const Radius.circular(7),
            topRight: const Radius.circular(7),
          ),
          _p(frame),
        );
      } else {
        for (final x in const [-50.0, 52.0]) {
          canvas.drawCircle(Offset(x, 36), 3.2, _p(Colors.white));
        }
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(-60, -6, 60, 10), const Radius.circular(7)),
      _white,
    );

    // Pillow.
    final pillowBox = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(-42, -9), width: 32, height: 16),
      const Radius.circular(8),
    );
    canvas.drawRRect(pillowBox, _p(pillow));
    canvas.drawRRect(pillowBox.deflate(3), _stroke(Colors.black.withValues(alpha: 0.05), 1));
    _showBed();

    // Blanket, with the sheet folded over at the top.
    final lump = sleeper != null ? 9.0 : 3.0;
    final cover = _blanket(lump);
    _tuckedIn(sleeper, cover);
    _hideBed();
    canvas.drawPath(cover, _p(blanket));
    canvas.save();
    canvas.clipPath(cover);
    switch (f) {
      case Furniture.starBed:
        for (final (x, y, r) in const [
          (-6.0, 4.0, 3.2),
          (16.0, -6.0, 2.4),
          (32.0, 8.0, 3.4),
          (48.0, -2.0, 2.2),
          (6.0, 12.0, 2.0),
        ]) {
          canvas.drawPath(_fivePoint(Offset(x, y), r), _p(const Color(0xFFFFD66B)));
        }
      case Furniture.cloudBed:
        for (var x = -14.0; x < 64; x += 16) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(x, 8), radius: 5),
            math.pi,
            math.pi,
            false,
            _stroke(blanketLight, 2),
          );
        }
      default:
        for (var x = -18.0; x < 64; x += 11) {
          for (var y = -4.0; y < 18; y += 9) {
            canvas.drawCircle(Offset(x + (y % 18 == 0 ? 0 : 5.5), y), 1.6, _p(blanketLight));
          }
        }
    }
    canvas.restore();
    // The sheet's folded edge, a thin band at the head end.
    final sheet = RRect.fromRectAndRadius(const Rect.fromLTRB(-30, -8, -23, 18), const Radius.circular(3.5));
    canvas.drawRRect(sheet, _p(Color.lerp(blanketLight, Colors.white, 0.6)!));
    _showBed();
    if (sleeper != null && _bedPass != _BedPass.bed) _zeds(const Offset(-46, -40));
  }

  /// A bed's blanket, puffed up by [lump] over whoever's under it.
  Path _blanket(double lump) => Path()
    ..moveTo(-26, -6)
    ..cubicTo(-12, -10 - lump, 30, -10 - lump, 58, -8)
    ..quadraticBezierTo(64, -7, 63, 0)
    ..lineTo(62, 14)
    ..quadraticBezierTo(62, 18, 57, 18)
    ..lineTo(-24, 18)
    ..quadraticBezierTo(-29, 18, -29, 13)
    ..close();

  /// How the bed inside the bubble bed sits: a little smaller than the
  /// others, and lower in the bubble.
  static const _bubbleBedScale = 0.78;
  static const _bubbleBedDrop = 8.0;

  /// A bed in a big bubble, floating up in the water and bobbing gently,
  /// with its shadow far below on the floor, [floorBelow] down from it.
  void _bubbleBed((AxoMorph, AxoOutfit, double)? sleeper, double? floorBelow) {
    final bob = 3 * math.sin(t * 0.8);
    if (floorBelow != null && _bedPass != _BedPass.bed) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, floorBelow), width: 84 - bob * 2, height: 8),
        _p(c.shadow.withValues(alpha: c.shadow.a * 0.7)),
      );
    }
    canvas.save();
    canvas.translate(0, bob);
    final bubble = Rect.fromCenter(center: const Offset(0, -6), width: 124, height: 104);
    _hideBed();
    canvas.drawOval(
      bubble,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(-18, -26), 80, [
          Colors.white.withValues(alpha: 0.22),
          const Color(0xFF9EDCFF).withValues(alpha: 0.42),
        ]),
    );
    _showBed();
    canvas.save();
    canvas.translate(0, _bubbleBedDrop);
    canvas.scale(_bubbleBedScale);
    const aqua = Color(0xFF7FD3E8), aquaLight = Color(0xFFB5ECF6), blanket = Color(0xFF8E9BFF);
    _hideBed();
    canvas.drawRRect(RRect.fromLTRBR(-62, 6, 64, 30, const Radius.circular(13)), _p(aqua));
    canvas.drawRRect(RRect.fromLTRBR(-58, 9, 60, 14, const Radius.circular(3)), _p(aquaLight));
    canvas.drawRRect(RRect.fromLTRBR(-60, -6, 60, 10, const Radius.circular(7)), _white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(-42, -9), width: 32, height: 16),
        const Radius.circular(8),
      ),
      _p(const Color(0xFFFFF4C9)),
    );
    _showBed();
    final cover = _blanket(sleeper != null ? 9.0 : 3.0);
    _tuckedIn(sleeper, cover);
    _hideBed();
    canvas.drawPath(cover, _p(blanket));
    canvas.save();
    canvas.clipPath(cover);
    for (final (x, y, r) in const [
      (-10.0, 2.0, 4.0),
      (10.0, -4.0, 2.6),
      (26.0, 6.0, 4.6),
      (44.0, -2.0, 3.0),
      (52.0, 10.0, 2.2),
    ]) {
      canvas.drawCircle(Offset(x, y), r, _stroke(Colors.white.withValues(alpha: 0.7), 1.3));
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(-30, -8, -23, 18), const Radius.circular(3.5)),
      _p(const Color(0xFFD6DBFF)),
    );
    _showBed();
    canvas.restore();
    _hideBed();
    // The bubble's skin, over everything inside it.
    canvas.drawOval(bubble, _stroke(Colors.white.withValues(alpha: 0.85), 2.2));
    canvas.drawArc(bubble.deflate(9), 3.55, 0.95, false, _stroke(Colors.white.withValues(alpha: 0.85), 3.4));
    canvas.drawCircle(const Offset(40, -38), 3.6, _p(Colors.white.withValues(alpha: 0.75)));
    canvas.drawCircle(const Offset(47, -29), 1.8, _p(Colors.white.withValues(alpha: 0.6)));
    // Little bubbles drifting up off the top.
    for (var i = 0; i < 3; i++) {
      final rise = (t * 8 + i * 9) % 24;
      canvas.drawCircle(
        Offset(-12 + i * 12 + math.sin(t + i) * 2, -60 - rise),
        1.6 + i * 0.5,
        _stroke(Colors.white.withValues(alpha: 0.75 * (1 - rise / 24)), 1),
      );
    }
    _showBed();
    canvas.restore();
    if (sleeper != null && _bedPass != _BedPass.bed) _zeds(Offset(-30, -34 + bob));
  }

  /// Where the axolotl sits to nap in each seat, around the spot the seat
  /// stands on: the middle of the seat's cushion, which it sinks into, and
  /// how tall it is there.
  static (Offset, double) _napSpot(Furniture f) => switch (f) {
    Furniture.eggChair => (const Offset(0, 6), 70.0),
    Furniture.shellChair => (const Offset(0, 26), 68.0),
    Furniture.beanBag => (const Offset(0, 12), 68.0),
    Furniture.cloudSofa => (const Offset(0, 22), 68.0),
    Furniture.hammock => (const Offset(0, 18), 64.0),
    Furniture.pouf => (const Offset(0, 16), 66.0),
    _ => (const Offset(0, 0), 68.0),
  };

  /// The axolotl napping in a chair or sofa: sitting, eyes shut, head
  /// nodding a little, with z's drifting up.
  void _napper(Furniture f, (AxoMorph, AxoOutfit, double) who) {
    final (morph, outfit, growth) = who;
    final (seat, h) = _napSpot(f);
    final w = h * AxoGeometry.width / AxoGeometry.height;
    final pose = AxoPose()
      ..lids = 1
      ..mouthX = 0.8
      ..mouthY = 0.45
      ..tilt = 0.1 + 0.03 * math.sin(t * 2 * math.pi / 4.8)
      ..breath = math.sin(t * 2 * math.pi / 4.8)
      ..time = t;
    canvas.save();
    // Sunk into the cushion: legs and tail tip out of sight.
    canvas.clipRect(Rect.fromLTRB(-200, -200, 200, seat.dy));
    canvas.translate(seat.dx - w / 2, seat.dy + h * 0.2 - h);
    paintAxo(canvas, Size(w, h), morph, outfit, pose, growth: growth);
    canvas.restore();
    _zeds(seat + Offset(-w * 0.1, -h * 0.75));
  }

  static const _cloudEdge = Color(0xFFCFE0F6);

  /// The axolotl asleep: its head on the pillow, eyes shut, breathing slowly;
  /// the blanket drawn after covers the rest, all but the tip of its tail.
  void _sleeper((AxoMorph, AxoOutfit, double) who) {
    final (morph, outfit, growth) = who;
    // The tail tip pokes out of the far end of the blanket.
    canvas.save();
    canvas.translate(60, 4);
    canvas.rotate(0.5 + 0.06 * math.sin(t * 0.9));
    final tip = Path()
      ..moveTo(0, -5)
      ..quadraticBezierTo(14, -6, 18, 2)
      ..quadraticBezierTo(12, 7, 0, 5)
      ..close();
    canvas.drawPath(tip, _p(morph.gill));
    canvas.restore();

    final pose = AxoPose()
      ..lids = 1
      ..mouthX = 0.8
      ..mouthY = 0.45
      ..breath = math.sin(t * 2 * math.pi / 4.8)
      ..time = t;
    const h = 88.0;
    const scale = h / AxoGeometry.height;
    canvas.save();
    // Nothing hangs below the mattress; the blanket hides the rest.
    canvas.clipRect(const Rect.fromLTRB(-90, -90, 90, 6));
    canvas.translate(-40, -12);
    canvas.rotate(-0.8);
    // A young one's head sits lower in the drawing: it's the head, not
    // the top of the drawing, that goes on the pillow.
    final head = axoHeadCentre(growth);
    canvas.translate(-(head.dx - AxoGeometry.left) * scale, -(head.dy - AxoGeometry.top) * scale);
    paintAxo(canvas, const Size(h * AxoGeometry.width / AxoGeometry.height, h), morph, outfit, pose, growth: growth);
    canvas.restore();
  }

  /// Three z's drifting up from [from], over and over.
  void _zeds(Offset from) {
    for (var i = 0; i < 3; i++) {
      final u = ((t / 3.2) + i / 3) % 1;
      final at = from + Offset(22 * u + 4 * math.sin(u * 6), -34 * u);
      final size = 4 + 4 * u;
      final alpha = (u < 0.2 ? u / 0.2 : 1 - (u - 0.2) / 0.8).clamp(0.0, 1.0);
      final z = Path()
        ..moveTo(at.dx - size / 2, at.dy - size / 2)
        ..lineTo(at.dx + size / 2, at.dy - size / 2)
        ..lineTo(at.dx - size / 2, at.dy + size / 2)
        ..lineTo(at.dx + size / 2, at.dy + size / 2);
      canvas.drawPath(
        z,
        Paint()
          ..color = const Color(0xFF6E82A7).withValues(alpha: 0.85 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  /// A five-pointed star.
  Path _fivePoint(Offset centre, double r) {
    final star = Path();
    for (var k = 0; k < 10; k++) {
      final a = -math.pi / 2 + k * math.pi / 5;
      final rad = k.isEven ? r : r * 0.45;
      final at = centre + Offset(rad * math.cos(a), rad * math.sin(a));
      k == 0 ? star.moveTo(at.dx, at.dy) : star.lineTo(at.dx, at.dy);
    }
    return star..close();
  }

  void _scallop() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 5), width: 20, height: 4), _p(c.shadow));
    canvas.save();
    canvas.rotate(-0.2);
    canvas.scale(1.25);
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
  }

  void _starfish() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 4), width: 18, height: 4), _p(c.shadow));
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5 + 0.3;
      final rad = i.isEven ? 8.5 : 3.6;
      final p = Offset(rad * math.cos(a), rad * math.sin(a) * 0.8);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      star..close(),
      Paint()
        ..color = const Color(0xFFFFB066)
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.5
        ..style = PaintingStyle.fill,
    );
    for (final d in const [Offset(0, -3), Offset(2.6, -0.4), Offset(-2.6, -0.4), Offset(1.6, 2.4), Offset(-1.6, 2.4)]) {
      canvas.drawCircle(d, 0.8, _p(const Color(0xFFFFE0B8)));
    }
  }

  void _conch() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 5), width: 28, height: 5), _p(c.shadow));
    // A spiral shell lying on its side: the spire to the left, the opening
    // to the right.
    final body = Path()
      ..moveTo(-14, 1)
      ..quadraticBezierTo(-6, -11, 6, -9)
      ..quadraticBezierTo(15, -6, 14, 1)
      ..quadraticBezierTo(12, 6, 2, 5)
      ..quadraticBezierTo(-8, 5, -14, 1)
      ..close();
    canvas.drawPath(body, _p(const Color(0xFFFFD9B8)));
    for (final x in const [-7.0, -2.0, 3.0]) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(x, -2), width: 6, height: 11),
        -1.2,
        2.4,
        false,
        _stroke(const Color(0xFFF2AE85), 1.1),
      );
    }
    canvas.drawOval(Rect.fromCenter(center: const Offset(8.5, -1), width: 8, height: 9), _p(const Color(0xFFFF9FB2)));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(9, -0.5), width: 4.5, height: 5.5),
      _p(const Color(0xFFFFC7D2)),
    );
  }

  void _sandDollar() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 4), width: 20, height: 4), _p(c.shadow));
    canvas.save();
    canvas.scale(1, 0.62);
    canvas.drawCircle(Offset.zero, 10, _p(const Color(0xFFF3E3C8)));
    canvas.drawCircle(Offset.zero, 10, _stroke(const Color(0xFFE2CDA8), 1));
    for (var k = 0; k < 5; k++) {
      final a = -math.pi / 2 + k * 2 * math.pi / 5;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(4.2 * math.cos(a), 4.2 * math.sin(a)), width: 2.2, height: 2.2),
        _p(const Color(0xFFD9BF95)),
      );
    }
    canvas.drawCircle(Offset.zero, 1.2, _p(const Color(0xFFD9BF95)));
    canvas.restore();
  }

  void _shellChair() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 48), width: 96, height: 11), _p(c.shadow));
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
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 47), width: 104, height: 11), _p(c.shadow));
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
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 44, height: 7), _p(c.shadow));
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
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 34, height: 8), _p(c.shadow));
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
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 46, height: 8), _p(c.shadow));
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
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 8), width: 54, height: 8), _p(c.shadow));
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
  }

  void _chestSparkles() {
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

  static final _portraitInside = RRect.fromLTRBR(-20, -16, 20, 18, const Radius.circular(4.5));

  void _portraitFrame() {
    canvas.drawLine(const Offset(0, -30), const Offset(-18, -20), _stroke(c.soft, 1.3));
    canvas.drawLine(const Offset(0, -30), const Offset(18, -20), _stroke(c.soft, 1.3));
    canvas.drawCircle(const Offset(0, -30), 2, _p(c.soft));
    canvas.drawRRect(RRect.fromLTRBR(-25, -21, 25, 23, const Radius.circular(7)), _white);
    final inside = _portraitInside;
    canvas.drawRRect(
      inside,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -16), const Offset(0, 18), [const Color(0xFFFFE3EC), c.wall]),
    );
  }

  void _portraitAxo(AxoMorph morph, AxoOutfit outfit) {
    canvas.save();
    canvas.clipRRect(_portraitInside);
    canvas.translate(-14.5, -13);
    paintAxo(canvas, const Size(29, 35), morph, outfit, AxoPose.rest);
    canvas.restore();
  }

  void _clockFace() {
    canvas.drawCircle(Offset.zero, 22, _p(c.shell));
    canvas.drawCircle(Offset.zero, 18, _white);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final d = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(d * 14.5, d * (i % 3 == 0 ? 11.5 : 13), _stroke(c.soft, i % 3 == 0 ? 2 : 1.3));
    }
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 20),
      3.6,
      0.8,
      false,
      _stroke(Colors.white.withValues(alpha: 0.5), 2),
    );
  }

  void _clockHands() {
    final now = DateTime.now();
    final minute = (now.minute + now.second / 60) / 60 * 2 * math.pi;
    final hour = ((now.hour % 12) + now.minute / 60) / 12 * 2 * math.pi;
    canvas.drawLine(Offset.zero, Offset(math.sin(hour), -math.cos(hour)) * 8.5, _stroke(c.shellInside, 3));
    canvas.drawLine(Offset.zero, Offset(math.sin(minute), -math.cos(minute)) * 12.5, _stroke(c.deep, 2.2));
    canvas.drawCircle(Offset.zero, 2.2, _p(c.shellInside));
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

  void _cloudSofa() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 49), width: 112, height: 10), _p(c.shadow));
    const lilac = Color(0xFFD9CCF7);
    const lilacDeep = Color(0xFFBBA6EE);
    // Back: three puffs.
    for (final (x, y, r) in const [(-34.0, 6.0, 21.0), (0.0, 2.0, 24.0), (34.0, 6.0, 21.0)]) {
      canvas.drawCircle(Offset(x, y), r, _p(lilac));
    }
    // Arms.
    for (final x in const [-46.0, 46.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 26), width: 30, height: 44), _p(lilacDeep));
    }
    // Seat body.
    canvas.drawRRect(
      RRect.fromLTRBR(-48, 16, 48, 44, const Radius.circular(14)),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 16), const Offset(0, 44), [
          Colors.white,
          const Color(0xFFEDE6FC),
        ]),
    );
    // Cushions.
    for (final x in const [-22.0, 22.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, 24), width: 40, height: 20), _white);
    }
    canvas.drawLine(const Offset(0, 16), const Offset(0, 34), _stroke(lilacDeep.withValues(alpha: 0.6), 1.6));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-12, -12), width: 24, height: 9),
      _p(Colors.white.withValues(alpha: 0.6)),
    );
  }

  void _hammock() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 49), width: 118, height: 9), _p(c.shadow));
    final wood = _p(const Color(0xFFC79A6B));
    for (final x in const [-54.0, 54.0]) {
      canvas.drawRRect(RRect.fromLTRBR(x - 3.5, -26, x + 3.5, 48, const Radius.circular(3.5)), wood);
      canvas.drawCircle(Offset(x, -26), 4.5, _p(const Color(0xFFB2855A)));
    }
    final sling = Path()
      ..moveTo(-54, -20)
      ..quadraticBezierTo(0, 62, 54, -20);
    canvas.drawPath(sling, _stroke(const Color(0xFF3F9A63), 14));
    canvas.drawPath(sling, _stroke(const Color(0xFF5DBB7D), 10));
    // Weave.
    for (var i = 1; i < 10; i++) {
      final v = i / 10;
      final x = -54 + 108 * v;
      final y = (1 - v) * (1 - v) * -20 + 2 * v * (1 - v) * 21 + v * v * -20;
      canvas.drawLine(Offset(x - 2.5, y - 4), Offset(x + 2.5, y + 4), _stroke(const Color(0xFF8FDDA8), 1.3));
    }
    canvas.drawPath(
      Path()
        ..moveTo(-34, -2)
        ..quadraticBezierTo(0, 28, 34, -2),
      _stroke(Colors.white.withValues(alpha: 0.35), 2.4),
    );
  }

  void _leaf(Offset base, Offset tip, double width, Color color) {
    final mid = Offset.lerp(base, tip, 0.5)!;
    final d = tip - base;
    final n = Offset(-d.dy, d.dx) / d.distance * width;
    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, base.dx, base.dy);
    canvas.drawPath(path, _p(color));
  }

  void _plantPot() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 40, height: 8), _p(c.shadow));
    const dark = Color(0xFF47A86C);
    const mid = Color(0xFF5DBB7D);
    const light = Color(0xFF72CC90);
    _leaf(const Offset(0, -10), const Offset(-22, -34), 7, dark);
    _leaf(const Offset(0, -10), const Offset(22, -36), 7, dark);
    _leaf(const Offset(0, -10), const Offset(-9, -52), 8, mid);
    _leaf(const Offset(0, -10), const Offset(11, -48), 8, light);
    _leaf(const Offset(0, -10), const Offset(-24, -20), 6, light);
    _leaf(const Offset(0, -10), const Offset(25, -21), 6, mid);
    final pot = Path()
      ..moveTo(-15, -12)
      ..lineTo(15, -12)
      ..lineTo(11, 5)
      ..quadraticBezierTo(0, 8, -11, 5)
      ..close();
    canvas.drawPath(
      pot,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(-15, 0), const Offset(15, 0), [
          const Color(0xFFE79A72),
          const Color(0xFFD4764F),
        ]),
    );
    canvas.drawRRect(RRect.fromLTRBR(-17, -14, 17, -7, const Radius.circular(3.5)), _p(const Color(0xFFEFA67E)));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-7, -1), width: 4, height: 9),
      _p(Colors.white.withValues(alpha: 0.3)),
    );
  }

  void _jellyLamp() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 40, height: 8), _p(c.shadow));
    const glowCentre = Offset(0, -32);
    canvas.drawCircle(
      glowCentre,
      30,
      Paint()
        ..shader = ui.Gradient.radial(glowCentre, 30, [
          const Color(0xFFFFE8F4).withValues(alpha: 0.65),
          const Color(0xFFFFE8F4).withValues(alpha: 0),
        ]),
    );
    // Stand.
    canvas.drawRRect(RRect.fromLTRBR(-1.8, -30, 1.8, 3, const Radius.circular(1.8)), _p(const Color(0xFFB9B2D6)));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 2), width: 26, height: 8), _p(const Color(0xFF9A92C4)));
    // Tentacles.
    for (final (x, len) in const [(-12.0, 16.0), (-5.0, 22.0), (3.0, 18.0), (11.0, 14.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, -31)
          ..quadraticBezierTo(x + 5, -31 + len * 0.5, x - 2, -31 + len),
        _stroke(const Color(0xFFFFB3D4).withValues(alpha: 0.9), 2.4),
      );
    }
    // Dome.
    final dome = Path()
      ..moveTo(-21, -30)
      ..cubicTo(-22, -56, 22, -56, 21, -30)
      ..quadraticBezierTo(14, -26, 7, -30)
      ..quadraticBezierTo(0, -26, -7, -30)
      ..quadraticBezierTo(-14, -26, -21, -30)
      ..close();
    canvas.drawPath(
      dome,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -52), const Offset(0, -28), [
          const Color(0xFFFFF1F8),
          const Color(0xFFFFB8DA),
        ]),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-8, -45), width: 11, height: 6),
      _p(Colors.white.withValues(alpha: 0.7)),
    );
  }

  void _sandcastle() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 58, height: 8), _p(c.shadow));
    const sand = Color(0xFFF3D49A);
    const sandDark = Color(0xFFE4BC78);
    void tower(double cx, double w, double top, Color color) {
      canvas.drawRect(Rect.fromLTRB(cx - w / 2, top, cx + w / 2, 4), _p(color));
      final cren = w / 3;
      for (var i = 0; i < 3; i += 2) {
        canvas.drawRect(Rect.fromLTWH(cx - w / 2 + i * cren, top - 4, cren, 4.5), _p(color));
      }
    }

    // Mound.
    canvas.drawPath(
      Path()
        ..moveTo(-28, 5)
        ..quadraticBezierTo(0, -10, 28, 5)
        ..quadraticBezierTo(0, 9, -28, 5)
        ..close(),
      _p(sandDark),
    );
    tower(-19, 13, -12, sandDark);
    tower(19, 13, -12, sandDark);
    tower(0, 18, -26, sand);
    // Door and windows.
    canvas.drawPath(
      Path()
        ..moveTo(-3.5, 4)
        ..lineTo(-3.5, -3)
        ..quadraticBezierTo(0, -8, 3.5, -3)
        ..lineTo(3.5, 4)
        ..close(),
      _p(sandDark),
    );
    canvas.drawRect(const Rect.fromLTWH(-1.5, -20, 3, 5), _p(sandDark));
    // Flag.
    canvas.drawLine(const Offset(0, -30), const Offset(0, -42), _stroke(const Color(0xFF9A7A4E), 1.4));
    canvas.drawPath(
      Path()
        ..moveTo(0.5, -42)
        ..lineTo(10, -39)
        ..lineTo(0.5, -36)
        ..close(),
      _p(const Color(0xFFFF7489)),
    );
    canvas.drawRect(
      const Rect.fromLTWH(-7, -23, 5, 10),
      _p(Colors.white.withValues(alpha: 0.25)),
    );
  }

  void _bubbleJar() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 36, height: 8), _p(c.shadow));
    final jar = RRect.fromLTRBR(-15, -28, 15, 4, const Radius.circular(10));
    canvas.drawRRect(
      jar,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -28), const Offset(0, 4), [
          const Color(0xFFDDF3FF),
          const Color(0xFFA9DCF7),
        ]),
    );
    for (final (x, y, r) in const [
      (-5.0, -2.0, 4.5),
      (6.0, -10.0, 3.5),
      (-6.0, -16.0, 2.6),
      (4.0, 0.0, 2.2),
      (7.0, -20.0, 2.0),
    ]) {
      canvas.drawCircle(Offset(x, y), r, _p(Colors.white.withValues(alpha: 0.55)));
      canvas.drawCircle(Offset(x, y), r, _stroke(Colors.white, 0.9));
    }
    canvas.drawRRect(jar, _stroke(Colors.white.withValues(alpha: 0.85), 1.3));
    canvas.drawRRect(RRect.fromLTRBR(-10, -34, 10, -27, const Radius.circular(3)), _p(const Color(0xFFC79A6B)));
    canvas.drawRRect(RRect.fromLTRBR(-10, -34, 10, -31, const Radius.circular(2)), _p(const Color(0xFFDDB187)));
    canvas.drawArc(
      Rect.fromLTRB(-12, -24, 12, 0),
      3.5,
      0.8,
      false,
      _stroke(Colors.white.withValues(alpha: 0.7), 2),
    );
    canvas.drawCircle(const Offset(0, -38), 2.6, _p(Colors.white.withValues(alpha: 0.7)));
  }

  void _shellMirror() {
    final frame = _p(const Color(0xFFFFB3C7));
    for (var i = 0; i < 12; i++) {
      final a = i * 2 * math.pi / 12;
      canvas.drawCircle(Offset(math.cos(a), math.sin(a)) * 20, 6, frame);
    }
    canvas.drawCircle(Offset.zero, 21, frame);
    canvas.drawCircle(Offset.zero, 21, _stroke(const Color(0xFFFF9AB6), 1));
    for (var i = 0; i < 12; i++) {
      final a = (i + 0.5) * 2 * math.pi / 12;
      canvas.drawLine(
        Offset(math.cos(a), math.sin(a)) * 16,
        Offset(math.cos(a), math.sin(a)) * 23,
        _stroke(const Color(0xFFFF9AB6).withValues(alpha: 0.8), 0.9),
      );
    }
    canvas.drawCircle(
      Offset.zero,
      15,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(-10, -12), const Offset(10, 12), [
          const Color(0xFFF1FAFF),
          const Color(0xFFB6E2F7),
        ]),
    );
    canvas.drawCircle(Offset.zero, 15, _stroke(Colors.white, 1.2));
    canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: 11), 3.6, 0.9, false, _stroke(Colors.white, 2.4));
  }

  void _starPoster() {
    canvas.drawLine(const Offset(0, -30), const Offset(-16, -20), _stroke(c.soft, 1.3));
    canvas.drawLine(const Offset(0, -30), const Offset(16, -20), _stroke(c.soft, 1.3));
    canvas.drawCircle(const Offset(0, -30), 2, _p(c.soft));
    canvas.drawRRect(RRect.fromLTRBR(-20, -21, 20, 23, const Radius.circular(6)), _white);
    canvas.drawRRect(
      RRect.fromLTRBR(-16, -17, 16, 19, const Radius.circular(3.5)),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -17), const Offset(0, 19), [
          const Color(0xFF3B3F87),
          const Color(0xFF6B5BC4),
        ]),
    );
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 8.0 : 3.4;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(-2 + math.cos(a) * r, -4 + math.sin(a) * r);
      i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
    }
    star.close();
    canvas.drawPath(star, _p(const Color(0xFFFFD86B)));
    canvas.drawPath(star, _stroke(const Color(0xFFFFD86B), 1.2));
    // Moon.
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: const Offset(6, 10), radius: 5)),
        Path()..addOval(Rect.fromCircle(center: const Offset(8.5, 8.5), radius: 4.6)),
      ),
      _p(const Color(0xFFFFF1B8)),
    );
    for (final (x, y) in const [(-10.0, -11.0), (9.0, -12.0), (-9.0, 11.0), (11.0, 0.0)]) {
      canvas.drawCircle(Offset(x, y), 0.9, _p(Colors.white.withValues(alpha: 0.9)));
    }
  }

  /// Two strings from a nail, for things hung on the wall.
  void _hangingStrings(double y, double halfWidth) {
    canvas.drawLine(const Offset(0, -30), Offset(-halfWidth, y), _stroke(c.soft, 1.3));
    canvas.drawLine(const Offset(0, -30), Offset(halfWidth, y), _stroke(c.soft, 1.3));
    canvas.drawCircle(const Offset(0, -30), 2, _p(c.soft));
  }

  void _wavePainting() {
    _hangingStrings(-18, 18);
    const wood = Color(0xFFE6C39A);
    canvas.drawRRect(RRect.fromLTRBR(-28, -19, 28, 23, const Radius.circular(4)), _p(wood));
    canvas.drawRRect(RRect.fromLTRBR(-28, -19, 28, 23, const Radius.circular(4)), _stroke(const Color(0xFFC9996A), 1));
    final inside = RRect.fromLTRBR(-24, -15, 24, 19, const Radius.circular(2));
    canvas.save();
    canvas.clipRRect(inside);
    canvas.drawRect(
      inside.outerRect,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -15), const Offset(0, 19), [
          const Color(0xFFFFE9CC),
          const Color(0xFFBFE2FF),
        ]),
    );
    canvas.drawCircle(const Offset(13, -6), 4, _p(const Color(0xFFFFC86B)));
    // The sea, and a wave curling over it.
    canvas.drawPath(
      Path()
        ..moveTo(-24, 9)
        ..quadraticBezierTo(0, 5, 24, 9)
        ..lineTo(24, 19)
        ..lineTo(-24, 19)
        ..close(),
      _p(const Color(0xFF5AA6EE)),
    );
    final curl = Path()
      ..moveTo(-24, 19)
      ..lineTo(-24, 3)
      ..cubicTo(-20, -10, 0, -12, 6, -2)
      ..quadraticBezierTo(0, -6, -4, -1)
      ..quadraticBezierTo(-6, 4, 1, 7)
      ..lineTo(24, 11)
      ..lineTo(24, 19)
      ..close();
    canvas.drawPath(curl, _p(const Color(0xFF2F7FD6)));
    final crest = Path()
      ..moveTo(-21, -1)
      ..cubicTo(-16, -9, 0, -10, 6, -2);
    canvas.drawPath(crest, _stroke(Colors.white, 1.8));
    for (final (x, y, r) in const [(8.0, 0.0, 1.2), (10.5, 2.5, 0.9), (-12.0, 12.0, 0.9), (14.0, 12.0, 1.0)]) {
      canvas.drawCircle(Offset(x, y), r, _white);
    }
    canvas.restore();
  }

  void _wallStarfish() {
    const coral = Color(0xFFFF8E72);
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 20.0 : 9.0;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(math.cos(a) * r, 1 + math.sin(a) * r);
      i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
    }
    star.close();
    // A thick stroke in the same colour rounds the tips.
    canvas.drawPath(star, _p(coral));
    canvas.drawPath(star, _stroke(coral, 5));
    final dot = _p(const Color(0xFFFFC7B0));
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      for (final r in const [7.0, 13.0]) {
        canvas.drawCircle(Offset(math.cos(a) * r, 1 + math.sin(a) * r), r == 7 ? 1.6 : 1.3, dot);
      }
    }
    canvas.drawCircle(const Offset(0, 1), 2.2, dot);
  }

  void _moonLight() {
    canvas.drawLine(const Offset(0, -30), const Offset(0, -13), _stroke(c.soft, 1.3));
    canvas.drawCircle(const Offset(0, -30), 2, _p(c.soft));
    // A soft glow behind it, breathing slowly.
    final glow = 0.45 + 0.12 * math.sin(t * 1.2);
    canvas.drawCircle(
      const Offset(-2, 3),
      24,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(-2, 3), 24, [
          const Color(0xFFFFF2B8).withValues(alpha: glow),
          const Color(0xFFFFF2B8).withValues(alpha: 0),
        ]),
    );
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: const Offset(-2, 3), radius: 16)),
      Path()..addOval(Rect.fromCircle(center: const Offset(7, -3), radius: 13)),
    );
    canvas.drawPath(moon, _p(const Color(0xFFFFE08A)));
    canvas.drawPath(moon, _stroke(const Color(0xFFF4C75A), 1));
    // Asleep: a closed eye and a pink cheek.
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(-9, 1), radius: 2.6),
      0.2,
      math.pi - 0.4,
      false,
      _stroke(const Color(0xFFB8862C), 1.3),
    );
    canvas.drawCircle(const Offset(-6.5, 7), 2, _p(const Color(0xFFFFB3B3).withValues(alpha: 0.8)));
    canvas.drawPath(_star(const Offset(12, 13), 3.4), _p(const Color(0xFFFFE08A)));
    canvas.drawPath(_star(const Offset(17, 4), 2.2), _p(const Color(0xFFFFE08A)));
  }

  void _anchorSign() {
    _hangingStrings(-17, 12);
    const wood = Color(0xFFE6C39A);
    canvas.drawCircle(const Offset(0, 2), 21, _p(wood));
    canvas.drawCircle(const Offset(0, 2), 21, _stroke(const Color(0xFFC9996A), 1));
    // A rope ring inside the rim.
    for (var i = 0; i < 24; i++) {
      final a = i * 2 * math.pi / 24;
      canvas.drawCircle(Offset(math.cos(a) * 17.5, 2 + math.sin(a) * 17.5), 1.3, _p(const Color(0xFFF6E3C4)));
    }
    final ink = _stroke(c.deep, 2.4);
    canvas.drawCircle(const Offset(0, -8), 2.8, _stroke(c.deep, 1.9));
    canvas.drawLine(const Offset(0, -5), const Offset(0, 14), ink);
    canvas.drawLine(const Offset(-6.5, -1.5), const Offset(6.5, -1.5), ink);
    canvas.drawPath(
      Path()
        ..moveTo(-10.5, 6)
        ..quadraticBezierTo(-9, 14, 0, 14)
        ..quadraticBezierTo(9, 14, 10.5, 6),
      ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-12.5, 8.5)
        ..lineTo(-10.5, 5)
        ..lineTo(-7.5, 7.5)
        ..moveTo(12.5, 8.5)
        ..lineTo(10.5, 5)
        ..lineTo(7.5, 7.5),
      _stroke(c.deep, 1.9),
    );
  }

  void _wallPlant() {
    canvas.drawCircle(const Offset(0, -34), 2, _p(c.soft));
    canvas.drawLine(const Offset(0, -34), const Offset(-10, -13), _stroke(c.soft, 1.2));
    canvas.drawLine(const Offset(0, -34), const Offset(10, -13), _stroke(c.soft, 1.2));
    const dark = Color(0xFF47A86C);
    const mid = Color(0xFF5DBB7D);
    const light = Color(0xFF72CC90);
    // Trailing vines with leaves.
    for (final (x, dir, color) in const [
      (-11.0, -1.0, dark),
      (11.0, 1.0, mid),
      (-4.0, -1.0, light),
      (5.0, 1.0, dark),
    ]) {
      final len = (x.abs() > 8) ? 32.0 : 24.0;
      canvas.drawPath(
        Path()
          ..moveTo(x, -4)
          ..quadraticBezierTo(x + dir * 9, -4 + len * 0.5, x + dir * 3, -4 + len),
        _stroke(color, 1.6),
      );
      for (var k = 1; k <= 3; k++) {
        final y = -4 + len * k / 3.4;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x + dir * (k.isOdd ? 6 : 2), y), width: 8, height: 5),
          _p(color),
        );
      }
    }
    // Leaves on top.
    _leaf(const Offset(0, -12), const Offset(-12, -25), 4, mid);
    _leaf(const Offset(0, -12), const Offset(12, -25), 4, light);
    _leaf(const Offset(0, -12), const Offset(0, -28), 4, dark);
    // Pot.
    final pot = Path()
      ..moveTo(-13, -14)
      ..lineTo(13, -14)
      ..lineTo(9, 1)
      ..quadraticBezierTo(0, 4, -9, 1)
      ..close();
    canvas.drawPath(pot, _p(const Color(0xFFE08A62)));
    canvas.drawRRect(RRect.fromLTRBR(-14.5, -16, 14.5, -10, const Radius.circular(3)), _p(const Color(0xFFEFA67E)));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-5, -4), width: 3.5, height: 8),
      _p(Colors.white.withValues(alpha: 0.3)),
    );
  }

  void _starRug() {
    final points = <Offset>[];
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 70.0 : 30.0;
      final a = -math.pi / 2 + i * math.pi / 5;
      points.add(Offset(math.cos(a) * r, math.sin(a) * r * 0.18));
    }
    final star = Path()..addPolygon(points, true);
    canvas.drawPath(star, _stroke(const Color(0xFFFF9B4A), 4));
    canvas.drawPath(star, _p(const Color(0xFFFF9B4A)));
    // Lighter ridge down each arm, with dots.
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final dir = Offset(math.cos(a), math.sin(a) * 0.18);
      canvas.drawLine(dir * 8, dir * 56, _stroke(const Color(0xFFFFC27E), 2.2));
      for (final r in const [20.0, 32.0, 44.0, 56.0]) {
        canvas.drawCircle(dir * r, 1.4, _p(const Color(0xFFFFE2B8)));
      }
    }
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 22, height: 5), _p(const Color(0xFFFFC27E)));
  }

  void _pouf() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 48), width: 94, height: 10), _p(c.shadow));
    canvas.drawRRect(
      RRect.fromLTRBR(-44, 8, 44, 49, const Radius.circular(20)),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 8), const Offset(0, 49), [
          const Color(0xFFFFC6DC),
          const Color(0xFFF29BC0),
        ]),
    );
    // A band of piping round the middle.
    canvas.drawPath(
      Path()
        ..moveTo(-43, 31)
        ..quadraticBezierTo(0, 40, 43, 31),
      _stroke(Colors.white.withValues(alpha: 0.75), 1.8),
    );
    // The soft top, tufted with three buttons.
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 15), width: 88, height: 22), _p(const Color(0xFFFFDCEA)));
    for (final x in const [-22.0, 0.0, 22.0]) {
      canvas.drawCircle(Offset(x, 15 + (x == 0 ? 1 : 0)), 2.3, _p(const Color(0xFFE88DB6)));
    }
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-20, 10), width: 20, height: 5),
      _p(Colors.white.withValues(alpha: 0.6)),
    );
  }

  void _fishBowl() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 40, height: 7), _p(c.shadow));
    canvas.drawRRect(RRect.fromLTRBR(-14, -2, 14, 8, const Radius.circular(3)), _p(const Color(0xFFD9A877)));
    canvas.drawRRect(RRect.fromLTRBR(-14, -2, 14, 1, const Radius.circular(1.5)), _p(const Color(0xFFE8BE92)));
    const centre = Offset(0, -22);
    final bowl = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: centre, radius: 22)),
      Path()..addRect(const Rect.fromLTRB(-30, -60, 30, -38)),
    );
    canvas.drawPath(bowl, _p(const Color(0xFFE4F5FF).withValues(alpha: 0.7)));
    canvas.save();
    canvas.clipPath(bowl);
    canvas.drawRect(
      const Rect.fromLTRB(-30, -32, 30, 10),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -32), const Offset(0, 0), [
          const Color(0xFF9ADAFF),
          const Color(0xFF55B6F2),
        ]),
    );
    _leaf(const Offset(11, -2), const Offset(14, -24), 3.4, const Color(0xFF5DBB7D));
    _leaf(const Offset(8, -2), const Offset(4, -18), 3, const Color(0xFF72CC90));
    for (final (x, colour) in const [(-9.0, Color(0xFFFF9EB5)), (-1.0, Color(0xFFFFD27A)), (7.0, Color(0xFF9EE3C2))]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, -2), width: 10, height: 6), _p(colour));
    }
    canvas.restore();
    canvas.drawLine(
      const Offset(-19.6, -32),
      const Offset(19.6, -32),
      _stroke(Colors.white.withValues(alpha: 0.85), 1.2),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -38), width: 30, height: 4.5),
      _stroke(const Color(0xFFB7E2FF), 2),
    );
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: 17),
      3.3,
      0.95,
      false,
      _stroke(Colors.white.withValues(alpha: 0.75), 2.4),
    );
  }

  /// The goldfish in the bowl, swimming to and fro.
  void _bowlFish() {
    final x = math.sin(t * 0.9) * 8;
    final left = math.cos(t * 0.9) < 0;
    canvas.save();
    canvas.translate(x, -18 + math.sin(t * 2.1) * 1.4);
    if (left) canvas.scale(-1, 1);
    canvas.drawPath(
      Path()
        ..moveTo(-4, 0)
        ..lineTo(-9.5, -3.6)
        ..quadraticBezierTo(-8, 0, -9.5, 3.6)
        ..close(),
      _p(const Color(0xFFFF7E3D)),
    );
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 12, height: 8), _p(const Color(0xFFFFA24D)));
    canvas.drawCircle(const Offset(3, -1), 1, _p(const Color(0xFF1C2140)));
    canvas.restore();
  }

  void _lighthouse() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 40, height: 8), _p(c.shadow));
    const lamp = Offset(0, -62);
    canvas.drawCircle(
      lamp,
      22,
      Paint()
        ..shader = ui.Gradient.radial(lamp, 22, [
          const Color(0xFFFFF1A8).withValues(alpha: 0.7),
          const Color(0xFFFFF1A8).withValues(alpha: 0),
        ]),
    );
    const coral = Color(0xFFFF7A85);
    final tower = Path()
      ..moveTo(-14, 5)
      ..lineTo(-9, -50)
      ..lineTo(9, -50)
      ..lineTo(14, 5)
      ..quadraticBezierTo(0, 9, -14, 5)
      ..close();
    canvas.drawPath(tower, _white);
    canvas.save();
    canvas.clipPath(tower);
    for (final (y0, y1) in const [(-42.0, -32.0), (-22.0, -12.0), (-2.0, 10.0)]) {
      canvas.drawRect(Rect.fromLTRB(-20, y0, 20, y1), _p(coral));
    }
    canvas.drawRect(const Rect.fromLTRB(-20, -50, -6, 10), _p(Colors.white.withValues(alpha: 0.22)));
    canvas.restore();
    // A little door.
    canvas.drawRRect(RRect.fromLTRBR(-3.5, -6, 3.5, 5, const Radius.circular(3.5)), _p(const Color(0xFF5A6BB0)));
    // The lamp room, its balcony and roof.
    canvas.drawRRect(RRect.fromLTRBR(-8, -69, 8, -52, const Radius.circular(2.5)), _p(const Color(0xFFFFF2B0)));
    canvas.drawLine(const Offset(0, -69), const Offset(0, -52), _stroke(const Color(0xFF5A6BB0), 1.4));
    canvas.drawRRect(RRect.fromLTRBR(-13, -54, 13, -49, const Radius.circular(2)), _p(const Color(0xFF5A6BB0)));
    canvas.drawPath(
      Path()
        ..moveTo(-11, -68)
        ..quadraticBezierTo(0, -82, 11, -68)
        ..close(),
      _p(coral),
    );
    canvas.drawCircle(const Offset(0, -77), 1.8, _p(const Color(0xFF5A6BB0)));
  }

  void _teaTable() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 50, height: 8), _p(c.shadow));
    const wood = Color(0xFFE6B98A), woodDeep = Color(0xFFC9915F);
    canvas.drawRRect(RRect.fromLTRBR(-3, -22, 3, 4, const Radius.circular(3)), _p(woodDeep));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 4), width: 26, height: 7), _p(woodDeep));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, -20), width: 66, height: 14), _p(woodDeep));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, -23), width: 66, height: 13), _p(wood));
    // A mint teapot.
    const mint = Color(0xFF8FD8C8), mintDeep = Color(0xFF6CC2B0);
    canvas.drawPath(
      Path()
        ..moveTo(-1, -31)
        ..quadraticBezierTo(5, -33, 7, -41),
      _stroke(mintDeep, 3),
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(-20, -32), width: 9, height: 11),
      1.6,
      3.2,
      false,
      _stroke(mintDeep, 2.4),
    );
    canvas.drawOval(Rect.fromCenter(center: const Offset(-10, -32), width: 22, height: 17), _p(mint));
    canvas.drawOval(Rect.fromCenter(center: const Offset(-10, -40), width: 11, height: 4), _p(mintDeep));
    canvas.drawCircle(const Offset(-10, -43), 1.9, _p(mintDeep));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-14, -35), width: 6, height: 4),
      _p(Colors.white.withValues(alpha: 0.5)),
    );
    // A cup of tea on a saucer.
    canvas.drawOval(Rect.fromCenter(center: const Offset(16, -26), width: 18, height: 4.5), _white);
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(23, -30), width: 6, height: 6),
      -1.4,
      2.8,
      false,
      _stroke(Colors.white, 1.8),
    );
    canvas.drawPath(
      Path()
        ..moveTo(10, -34)
        ..lineTo(22, -34)
        ..quadraticBezierTo(21, -27, 16, -27)
        ..quadraticBezierTo(11, -27, 10, -34)
        ..close(),
      _white,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(16, -34), width: 11, height: 2.6),
      _p(const Color(0xFFC8875A)),
    );
    // Steam.
    for (final x in const [13.0, 19.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, -37)
          ..quadraticBezierTo(x - 3, -41, x, -44)
          ..quadraticBezierTo(x + 3, -47, x, -50),
        _stroke(Colors.white.withValues(alpha: 0.75), 1.4),
      );
    }
  }

  void _octopus() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 48, height: 7), _p(c.shadow));
    const body = Color(0xFFBBA2FF), deep = Color(0xFF9E84F0);
    for (final x in const [-20.0, -12.0, -4.0, 4.0, 12.0, 20.0]) {
      final side = x.sign;
      final leg = Path()
        ..moveTo(x * 0.45, -8)
        ..quadraticBezierTo(x * 0.95, 1, x + side * 4, 1);
      canvas.drawPath(leg, _stroke(deep, 7));
      canvas.drawCircle(Offset(x + side * 4.5, -1.5), 2.4, _p(deep));
    }
    final head = Rect.fromCenter(center: const Offset(0, -16), width: 40, height: 38);
    canvas.drawOval(
      head,
      Paint()..shader = ui.Gradient.linear(head.topCenter, head.bottomCenter, [const Color(0xFFD3C3FF), body]),
    );
    for (final (x, y, rad) in const [(-10.0, -27.0, 2.6), (9.0, -29.0, 2.0), (13.0, -21.0, 1.6)]) {
      canvas.drawCircle(Offset(x, y), rad, _p(Colors.white.withValues(alpha: 0.4)));
    }
    for (final x in const [-7.0, 7.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, -14), width: 5.2, height: 6), _p(const Color(0xFF2B2550)));
      canvas.drawCircle(Offset(x - 1, -15.6), 1.1, _white);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x * 1.75, -8.5), width: 6, height: 3),
        _p(const Color(0x66FF8FB8)),
      );
    }
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -10), width: 6, height: 4),
      0.3,
      math.pi - 0.6,
      false,
      _stroke(const Color(0xFF2B2550), 1.4),
    );
  }

  void _pearlLamp() {
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 7), width: 54, height: 8), _p(c.shadow));
    const pearl = Offset(0, -12);
    canvas.drawCircle(
      pearl,
      30,
      Paint()
        ..shader = ui.Gradient.radial(pearl, 30, [
          const Color(0xFFFFF4FA).withValues(alpha: 0.85),
          const Color(0xFFFFE3F0).withValues(alpha: 0),
        ]),
    );
    // The open lid, standing up behind.
    const hinge = Offset(0, -6);
    const rad = 24.0;
    final lid = Path()..moveTo(hinge.dx - rad, hinge.dy);
    const n = 7;
    for (var k = 0; k < n; k++) {
      final a0 = math.pi + k * math.pi / n, a1 = math.pi + (k + 1) * math.pi / n, am = (a0 + a1) / 2;
      lid.quadraticBezierTo(
        hinge.dx + (rad + 8) * math.cos(am),
        hinge.dy + (rad + 8) * math.sin(am),
        hinge.dx + rad * math.cos(a1),
        hinge.dy + rad * math.sin(a1),
      );
    }
    lid.close();
    canvas.drawPath(
      lid,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -36), hinge, [const Color(0xFFFFD9EA), const Color(0xFFF6B2D0)]),
    );
    final ridge = _stroke(const Color(0xFFEC9CC0), 1.8);
    for (var k = 1; k < n; k++) {
      final a = math.pi + k * math.pi / n;
      canvas.drawLine(hinge, hinge + Offset(math.cos(a), math.sin(a)) * (rad - 3), ridge);
    }
    // The pearl, glowing.
    canvas.drawCircle(
      pearl,
      9,
      Paint()..shader = ui.Gradient.radial(pearl + const Offset(-3, -3), 11, [Colors.white, const Color(0xFFEDE4FF)]),
    );
    canvas.drawCircle(pearl + const Offset(-3, -3.5), 2, _white);
    // The bottom shell, holding it.
    canvas.drawPath(
      Path()
        ..moveTo(-28, -6)
        ..quadraticBezierTo(0, 16, 28, -6)
        ..quadraticBezierTo(0, -1, -28, -6)
        ..close(),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -6), const Offset(0, 6), [
          const Color(0xFFF9C3DB),
          const Color(0xFFEFA0C4),
        ]),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-26, -5.5)
        ..quadraticBezierTo(0, -0.5, 26, -5.5),
      _stroke(Colors.white.withValues(alpha: 0.7), 1.4),
    );
  }

  void _shellGarland() {
    const a = Offset(-46, -10), b = Offset(46, -10);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(0, 10, b.dx, b.dy),
      _stroke(const Color(0xFFC9A57C), 1.4),
    );
    for (final pin in const [a, b]) {
      canvas.drawCircle(pin, 2, _p(c.soft));
    }
    const colours = [Color(0xFFFFB3C8), Color(0xFFFFD27A), Color(0xFF9EE3C2), Color(0xFFC3B2FF)];
    for (var i = 0; i < 6; i++) {
      final u = (i + 0.5) / 6;
      final p = Offset(-46 + 92 * u, -10 + 40 * u * (1 - u));
      final colour = colours[i % colours.length];
      // A little scallop hung by its hinge.
      final base = p + const Offset(0, 2);
      final fan = Path()..moveTo(base.dx + 6, base.dy);
      const n = 5;
      for (var k = 0; k < n; k++) {
        final a0 = k * math.pi / n, a1 = (k + 1) * math.pi / n, am = (a0 + a1) / 2;
        fan.quadraticBezierTo(
          base.dx + 8 * math.cos(am),
          base.dy + 8 * math.sin(am),
          base.dx + 6 * math.cos(a1),
          base.dy + 6 * math.sin(a1),
        );
      }
      fan.close();
      canvas.drawPath(fan, _p(colour));
      final ridge = _stroke(Color.lerp(colour, Colors.black, 0.12)!, 0.9);
      for (var k = 1; k < n; k++) {
        final ang = k * math.pi / n;
        canvas.drawLine(base, base + Offset(math.cos(ang), math.sin(ang)) * 5, ridge);
      }
      canvas.drawCircle(base, 1.4, _p(Color.lerp(colour, Colors.black, 0.12)!));
    }
  }

  void _lifeRing() {
    const rope = Color(0xFFC9A57C);
    canvas.drawLine(const Offset(0, -30), const Offset(-10, -21.5), _stroke(rope, 1.6));
    canvas.drawLine(const Offset(0, -30), const Offset(10, -21.5), _stroke(rope, 1.6));
    canvas.drawCircle(const Offset(0, -30), 2, _p(c.soft));
    const ring = Rect.fromLTRB(-18, -18, 18, 18);
    canvas.drawCircle(
      const Offset(1.5, 2.5),
      18,
      Paint()
        ..color = c.shadow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13,
    );
    canvas.drawCircle(
      Offset.zero,
      18,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    for (var k = 0; k < 4; k++) {
      canvas.drawArc(
        ring,
        k * math.pi / 2 + math.pi / 4 - 0.4,
        0.8,
        false,
        Paint()
          ..color = const Color(0xFFFF7A85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
    }
    canvas.drawCircle(Offset.zero, 18, _stroke(rope.withValues(alpha: 0.9), 1.2));
    canvas.drawArc(
      const Rect.fromLTRB(-21, -21, 21, 21),
      3.5,
      0.9,
      false,
      _stroke(Colors.white.withValues(alpha: 0.7), 2),
    );
  }

  void _bubbleRug() {
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 140, height: 27),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -13), const Offset(0, 13), [
          const Color(0xFFB4E4FA),
          const Color(0xFF8CD0F2),
        ]),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 126, height: 21),
      _stroke(Colors.white.withValues(alpha: 0.9), 1.6),
    );
    for (final (x, y, rad) in const [
      (-42.0, -1.0, 6.0),
      (-22.0, 4.0, 3.6),
      (-6.0, -4.0, 5.2),
      (14.0, 3.0, 6.6),
      (34.0, -3.0, 4.0),
      (50.0, 2.0, 3.0),
      (-55.0, 3.0, 2.6),
      (0.0, 5.5, 2.4),
    ]) {
      final bubble = Rect.fromCenter(center: Offset(x, y), width: rad * 2, height: rad * 0.95);
      canvas.drawOval(bubble, _p(Colors.white.withValues(alpha: 0.3)));
      canvas.drawOval(bubble, _stroke(Colors.white.withValues(alpha: 0.85), 1.1));
      canvas.drawCircle(Offset(x - rad * 0.4, y - rad * 0.15), 0.9, _white);
    }
  }
}

Float64List _matrix(List<double> m) =>
    Float64List.fromList([m[0], m[1], 0, 0, m[2], m[3], 0, 0, 0, 0, 1, 0, m[4], m[5], 0, 1]);

/// The parts of a bed to draw: all of it, or one of the two goes a tinted
/// bed takes.
enum _BedPass { all, bed, sleeper }

/// Where the axolotl ends up resting in [p], as it would stand there, in
/// room units: the point under its head that it's placed by (see
/// [LivingAxo.headX]), how tall it is, and how far it's turned. Swimming
/// over to rest, it heads here.
(Offset, double, double) restLanding(Placed p, {double growth = 1}) {
  double headX(double h) => (AxoGeometry.headCentre.dx - AxoGeometry.left) * h / AxoGeometry.height;
  // Standing, its feet are this far up the drawing.
  const feet = 0.9795;
  if (p.furniture.isBed) {
    // Lying with its head on the pillow, at (-40, -12) in the bed.
    final scale = p.furniture == Furniture.bubbleBed ? _Room._bubbleBedScale : 1.0;
    final drop = p.furniture == Furniture.bubbleBed ? _Room._bubbleBedDrop : 0.0;
    final h = 88 * scale;
    final pillow = Offset(-40 * scale, -12 * scale + drop);
    // Its own head, lower in the drawing while it's young, is what lands
    // on the pillow.
    final own = (axoHeadCentre(growth) - const Offset(AxoGeometry.left, AxoGeometry.top)) * (h / AxoGeometry.height);
    return (p.at + pillow + Offset(headX(h) - own.dx, feet * h - own.dy), h, -0.8);
  }
  // Sitting in the seat: the nap drawing's own box.
  final (seat, h) = _Room._napSpot(p.furniture);
  final w = h * AxoGeometry.width / AxoGeometry.height;
  return (p.at + Offset(seat.dx - w / 2 + headX(h), seat.dy + 0.2 * h - (1 - feet) * h), h, 0);
}

/// One piece of furniture on its own, for the shop.
/// A close-up of a wallpaper, window, door or floor in an empty room, for the
/// Market's cards.
class RoomStylePicture extends StatelessWidget {
  const RoomStylePicture({super.key, required this.style, required this.size});

  final RoomStyle style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final region = switch (style.part) {
      RoomPart.wallpaper => const Rect.fromLTWH(270, 113, 72, 72),
      RoomPart.window => const Rect.fromLTRB(100, 30, 260, 162),
      RoomPart.door => const Rect.fromLTRB(246, 181, 354, 313),
      RoomPart.ground => const Rect.fromLTWH(130, 318, 80, 80),
    };
    final box = Size.square(size);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.18),
      child: CustomPaint(
        size: box,
        painter: RoomPainter(
          palette: context.wm,
          setup: const RoomSetup([]).styled(style),
          morph: AxoMorph.mist,
          outfit: AxoOutfit.none,
          layout: RoomLayout.focus(box, region),
          clock: const AlwaysStoppedAnimation(0),
        ),
      ),
    );
  }
}

class FurniturePicture extends ConsumerWidget {
  const FurniturePicture({super.key, required this.furniture, required this.size, this.morph = AxoMorph.mist});

  final Furniture furniture;
  final double size;
  final AxoMorph morph;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sprite = ref.watch(furnitureSpritesProvider).value?[furniture];
    return CustomPaint(
      size: Size.square(size),
      painter: FurniturePainter(furniture, context.wm, morph, sprite: sprite),
    );
  }
}

/// Draws one piece of furniture filling its box, for the market's tiles and
/// for exporting sprites.
class FurniturePainter extends CustomPainter {
  FurniturePainter(this.furniture, this.palette, this.morph, {this.sprite, this.staticOnly = false, this.fill = 0.9});

  final Furniture furniture;
  final WmPalette palette;
  final AxoMorph morph;
  final ui.Image? sprite;

  /// Leaves out the moving bits, for a sprite to draw over.
  final bool staticOnly;

  /// How much of the canvas the piece fills; 1 maps its box exactly.
  final double fill;

  @override
  void paint(Canvas canvas, Size size) {
    final box = furniture.box;
    final scale = math.min(size.width / box.width, size.height / box.height) * fill;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-box.center.dx, -box.center.dy);
    _Room(canvas, RoomColors(palette), 0, palette.hueShift).furniture(
      furniture,
      Offset.zero,
      morph: morph,
      sprite: sprite,
      staticOnly: staticOnly,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(FurniturePainter old) =>
      old.furniture != furniture || old.palette != palette || old.morph != morph || old.sprite != sprite;
}
