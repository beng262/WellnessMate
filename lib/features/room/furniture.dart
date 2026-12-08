import 'dart:math' as math;

import 'dart:ui' show Color, Offset, Rect;

import 'package:flutter/foundation.dart';

/// Spots in the room that hold one piece of furniture each.
enum RoomSlot {
  /// Chairs, sofas and beds: anywhere the axolotl can rest.
  seat('Seat or bed'),
  floor('Floor'),
  wall('Wall'),
  rug('Rug'),

  /// A cushion, usually on a seat.
  cushion('Cushion');

  const RoomSlot(this.label);

  final String label;
}

/// Each piece is a sprite, `assets/furniture/<name>.png`, that can be
/// redrawn by hand (see docs/sprites.md). [box] is where the sprite goes, in
/// room units around the spot the piece stands on; the picture is stretched
/// to fill it, so a redrawn sprite should keep the same proportions.
enum Furniture {
  eggChair(RoomSlot.seat, 'Egg chair', Rect.fromLTRB(-56, -63, 56, 56), themed: true),
  shellChair(RoomSlot.seat, 'Shell chair', Rect.fromLTRB(-62, -40, 62, 54)),
  beanBag(RoomSlot.seat, 'Bean bag', Rect.fromLTRB(-54, -18, 54, 54)),
  rock(RoomSlot.floor, 'Pebble', Rect.fromLTRB(-24, -16, 30, 14), themed: true),
  seaweed(RoomSlot.floor, 'Seaweed', Rect.fromLTRB(-24, -84, 28, 12)),
  coralReef(RoomSlot.floor, 'Coral', Rect.fromLTRB(-30, -56, 30, 12)),
  chest(RoomSlot.floor, 'Treasure chest', Rect.fromLTRB(-28, -46, 28, 14)),
  shelf(RoomSlot.wall, 'Bookshelf', Rect.fromLTRB(-38, -24, 38, 32)),
  portrait(RoomSlot.wall, 'Portrait', Rect.fromLTRB(-27, -33, 27, 25)),
  clock(RoomSlot.wall, 'Clock', Rect.fromLTRB(-24, -24, 24, 24), themed: true),
  stripeRug(RoomSlot.rug, 'Striped rug', Rect.fromLTRB(-72, -18, 72, 18), themed: true),
  shellRug(RoomSlot.rug, 'Shell rug', Rect.fromLTRB(-72, -18, 72, 18)),
  cloudSofa(RoomSlot.seat, 'Cloud sofa', Rect.fromLTRB(-62, -22, 62, 54)),
  hammock(RoomSlot.seat, 'Kelp hammock', Rect.fromLTRB(-64, -30, 64, 54)),
  plantPot(RoomSlot.floor, 'Potted plant', Rect.fromLTRB(-28, -54, 28, 12)),
  floorLamp(RoomSlot.floor, 'Jelly lamp', Rect.fromLTRB(-32, -62, 32, 12)),
  sandcastle(RoomSlot.floor, 'Sandcastle', Rect.fromLTRB(-30, -44, 30, 12)),
  bubbleJar(RoomSlot.floor, 'Bubble jar', Rect.fromLTRB(-20, -42, 20, 12)),
  shellMirror(RoomSlot.wall, 'Shell mirror', Rect.fromLTRB(-26, -26, 26, 26)),
  starPoster(RoomSlot.wall, 'Star poster', Rect.fromLTRB(-22, -33, 22, 25)),
  wallPlant(RoomSlot.wall, 'Hanging plant', Rect.fromLTRB(-26, -37, 26, 32)),
  starRug(RoomSlot.rug, 'Starfish rug', Rect.fromLTRB(-72, -16, 72, 14)),
  wavePainting(RoomSlot.wall, 'Wave painting', Rect.fromLTRB(-30, -33, 30, 25)),
  wallStarfish(RoomSlot.wall, 'Wall starfish', Rect.fromLTRB(-26, -26, 26, 26)),
  moonLight(RoomSlot.wall, 'Moon light', Rect.fromLTRB(-26, -32, 26, 26)),
  anchorSign(RoomSlot.wall, 'Anchor sign', Rect.fromLTRB(-25, -33, 25, 25)),
  puffPillow(RoomSlot.cushion, 'Puff cushion', Rect.fromLTRB(-17, -15, 17, 15), themed: true),
  heartPillow(RoomSlot.cushion, 'Heart cushion', Rect.fromLTRB(-17, -15, 17, 15)),
  starPillow(RoomSlot.cushion, 'Star cushion', Rect.fromLTRB(-17, -15, 17, 15)),
  shellPillow(RoomSlot.cushion, 'Shell cushion', Rect.fromLTRB(-17, -15, 17, 15)),
  clamBed(RoomSlot.seat, 'Clam bed', Rect.fromLTRB(-68, -52, 68, 40)),
  cloudBed(RoomSlot.seat, 'Cloud bed', Rect.fromLTRB(-68, -46, 68, 40)),
  starBed(RoomSlot.seat, 'Starry bed', Rect.fromLTRB(-68, -56, 68, 40)),
  scallop(RoomSlot.floor, 'Scallop shell', Rect.fromLTRB(-12, -10, 12, 7)),
  starfish(RoomSlot.floor, 'Starfish', Rect.fromLTRB(-10, -9, 10, 7)),
  conch(RoomSlot.floor, 'Conch shell', Rect.fromLTRB(-15, -12, 15, 7)),
  sandDollar(RoomSlot.floor, 'Sand dollar', Rect.fromLTRB(-11, -7, 11, 7)),
  pouf(RoomSlot.seat, 'Comfy pouf', Rect.fromLTRB(-48, 2, 48, 54)),
  fishBowl(RoomSlot.floor, 'Fish bowl', Rect.fromLTRB(-26, -48, 26, 12)),
  lighthouseLamp(RoomSlot.floor, 'Lighthouse lamp', Rect.fromLTRB(-22, -82, 22, 12)),
  teaTable(RoomSlot.floor, 'Tea table', Rect.fromLTRB(-34, -52, 34, 12)),
  octopusPlush(RoomSlot.floor, 'Octopus plush', Rect.fromLTRB(-28, -38, 28, 12)),
  pearlLamp(RoomSlot.floor, 'Pearl lamp', Rect.fromLTRB(-32, -48, 32, 12)),
  shellGarland(RoomSlot.wall, 'Shell garland', Rect.fromLTRB(-50, -16, 50, 22)),
  lifeRing(RoomSlot.wall, 'Life ring', Rect.fromLTRB(-27, -33, 27, 26)),
  bubbleRug(RoomSlot.rug, 'Bubble rug', Rect.fromLTRB(-72, -18, 72, 18)),
  bubbleBed(RoomSlot.seat, 'Bubble bed', Rect.fromLTRB(-66, -84, 66, 52));

  const Furniture(this.slot, this.label, this.box, {this.themed = false});

  final RoomSlot slot;
  final String label;
  final Rect box;

  /// Drawn in Ocean Blue and white, and turned to each theme's colour.
  final bool themed;

  String get sprite => 'assets/furniture/$name.png';

  /// A bed: the axolotl sleeps tucked under its blanket.
  bool get isBed => this == clamBed || this == cloudBed || this == starBed || this == bubbleBed;

  /// Floats up in the water instead of standing on the floor.
  bool get floats => this == bubbleBed;

  /// Somewhere the axolotl can rest: a bed, or a chair or sofa to nap in.
  bool get isRestSpot => slot == RoomSlot.seat;

  /// Where a new one goes, in room units: the spot it stands on.
  Offset get home => switch (this) {
    scallop => const Offset(334, 300),
    starfish => const Offset(24, 297),
    conch => const Offset(300, 304),
    sandDollar => const Offset(150, 306),
    clamBed || cloudBed || starBed => const Offset(292, 262),
    bubbleBed => const Offset(290, 140),
    _ => switch (slot) {
      RoomSlot.seat => const Offset(68, 250),
      RoomSlot.floor => const Offset(112, 292),
      RoomSlot.wall => const Offset(68, 140),
      RoomSlot.rug => const Offset(180, 304),
      RoomSlot.cushion => const Offset(47, 253),
    },
  };

  /// Keeps [at] where this piece can go: wall pieces on the wall, rugs flat
  /// on the floor, everything else standing on the floor.
  Offset fit(Offset at) {
    if (floats) return Offset(at.dx.clamp(4 - box.left, 356 - box.right), at.dy.clamp(100.0, 205.0));
    final x = at.dx.clamp(0.0, 360.0);
    return switch (slot) {
      RoomSlot.wall => Offset(
        at.dx.clamp(4 - box.left, 356 - box.right),
        at.dy.clamp(40 - box.top, 264 - box.bottom),
      ),
      RoomSlot.rug => Offset(x, at.dy.clamp(292.0, 316.0)),
      // Up on a seat, or anywhere down to the floor.
      RoomSlot.cushion => Offset(x, at.dy.clamp(236.0, 318 - box.bottom)),
      _ => Offset(x, at.dy.clamp(280 - box.bottom, 318 - box.bottom)),
    };
  }

  static Furniture? fromStored(Object? value) {
    for (final f in values) {
      if (f.name == value) return f;
    }
    return null;
  }
}

/// The room's surfaces, each with one style at a time.
enum RoomPart {
  wallpaper('Wallpaper'),
  window('Window'),
  door('Door'),
  ground('Floor');

  const RoomPart(this.label);

  final String label;

  /// The free style every room starts with; it follows the theme.
  RoomStyle get starter => RoomStyle.values.firstWhere((s) => s.part == this);
}

/// The pattern on a wallpaper.
enum WallPattern { stripes, bubbles, waves, scales, stars, gingham, dots, hearts, clouds, kelp, diamonds, planks }

/// The pattern on a floor. Patterns are drawn in perspective, packed close
/// at the back wall and spreading out towards the bottom of the screen.
enum FloorPattern { plain, stars, galaxy, dots, checker, rainbow, planks, tiles, pebbles, hearts, ripples }

/// A wallpaper, window, door or floor. [colour] is null for the ones that take the
/// theme's colour; the first of each part is the free starter.
enum RoomStyle {
  stripes(RoomPart.wallpaper, 'Soft stripes', pattern: WallPattern.stripes),
  bubbles(RoomPart.wallpaper, 'Bubbles', pattern: WallPattern.bubbles),
  waves(RoomPart.wallpaper, 'Seafoam waves', colour: Color(0xFFCDEEE4), pattern: WallPattern.waves),
  scales(RoomPart.wallpaper, 'Peach scales', colour: Color(0xFFFFE0D1), pattern: WallPattern.scales),
  gingham(RoomPart.wallpaper, 'Lemon gingham', colour: Color(0xFFFFF0C2), pattern: WallPattern.gingham),
  lilacStripes(RoomPart.wallpaper, 'Lilac stripes', colour: Color(0xFFE4DCFF), pattern: WallPattern.stripes),
  starry(RoomPart.wallpaper, 'Starry night', colour: Color(0xFF5A6BB0), pattern: WallPattern.stars),
  peachStripes(RoomPart.wallpaper, 'Peach stripes', colour: Color(0xFFFFE0CC), pattern: WallPattern.stripes),
  mintDots(RoomPart.wallpaper, 'Mint dots', colour: Color(0xFFD3F2E4), pattern: WallPattern.dots),
  sweethearts(RoomPart.wallpaper, 'Sweethearts', colour: Color(0xFFFFDCE7), pattern: WallPattern.hearts),
  cloudySky(RoomPart.wallpaper, 'Cloudy sky', colour: Color(0xFFCDE5FF), pattern: WallPattern.clouds),
  kelpForest(RoomPart.wallpaper, 'Kelp forest', colour: Color(0xFFC6EAD0), pattern: WallPattern.kelp),
  diamonds(RoomPart.wallpaper, 'Lavender diamonds', colour: Color(0xFFE3D9FF), pattern: WallPattern.diamonds),
  cabinWood(RoomPart.wallpaper, 'Cabin wood', colour: Color(0xFFEACDA8), pattern: WallPattern.planks),

  porthole(RoomPart.window, 'Porthole'),
  archWindow(RoomPart.window, 'Arched window'),
  pictureWindow(RoomPart.window, 'Picture window'),
  twinPortholes(RoomPart.window, 'Twin portholes'),
  starWindow(RoomPart.window, 'Star window'),
  heartWindow(RoomPart.window, 'Heart window'),
  flowerWindow(RoomPart.window, 'Flower window'),

  blueDoor(RoomPart.door, 'Porthole door'),
  coralDoor(RoomPart.door, 'Coral door', colour: Color(0xFFFF9BB2)),
  kelpDoor(RoomPart.door, 'Kelp door', colour: Color(0xFF6CCB9E)),
  sunnyDoor(RoomPart.door, 'Sunny door', colour: Color(0xFFFFC552)),
  lilacDoor(RoomPart.door, 'Lilac door', colour: Color(0xFFAE9BFF)),
  woodDoor(RoomPart.door, 'Driftwood door', colour: Color(0xFFC79A70)),

  oceanFloor(RoomPart.ground, 'Ocean floor'),
  sandFloor(RoomPart.ground, 'Sand', colour: Color(0xFFF2DDB4)),
  pinkSand(RoomPart.ground, 'Pink sand', colour: Color(0xFFFFD0D7)),
  seafoamFloor(RoomPart.ground, 'Seafoam', colour: Color(0xFFBFEBD9)),
  lilacFloor(RoomPart.ground, 'Lilac', colour: Color(0xFFD9CFFF)),
  deepFloor(RoomPart.ground, 'Deep sea', colour: Color(0xFF4F6EAD)),
  starryFloor(RoomPart.ground, 'Starry floor', colour: Color(0xFF2E3A78), floorPattern: FloorPattern.stars),
  galaxyFloor(RoomPart.ground, 'Galaxy swirl', colour: Color(0xFF2C2160), floorPattern: FloorPattern.galaxy),
  candyFloor(RoomPart.ground, 'Candy dots', colour: Color(0xFFFFE6F0), floorPattern: FloorPattern.dots),
  checkerFloor(RoomPart.ground, 'Checkerboard', colour: Color(0xFFFFF3DC), floorPattern: FloorPattern.checker),
  rainbowFloor(RoomPart.ground, 'Rainbow sand', colour: Color(0xFFFFD9D9), floorPattern: FloorPattern.rainbow),
  peachFloor(RoomPart.ground, 'Peach', colour: Color(0xFFFFDCC6)),
  lemonFloor(RoomPart.ground, 'Lemon', colour: Color(0xFFFFF0B5)),
  woodFloor(RoomPart.ground, 'Wood planks', colour: Color(0xFFDDB68E), floorPattern: FloorPattern.planks),
  mintTiles(RoomPart.ground, 'Mint tiles', colour: Color(0xFFC9EEDF), floorPattern: FloorPattern.tiles),
  pebblePath(RoomPart.ground, 'Pebble path', colour: Color(0xFFE6E9EF), floorPattern: FloorPattern.pebbles),
  heartFloor(RoomPart.ground, 'Heart carpet', colour: Color(0xFFFFD9E4), floorPattern: FloorPattern.hearts),
  rippleFloor(RoomPart.ground, 'Ripples', colour: Color(0xFFC9E4FF), floorPattern: FloorPattern.ripples);

  const RoomStyle(
    this.part,
    this.label, {
    this.colour,
    this.pattern = WallPattern.stripes,
    this.floorPattern = FloorPattern.plain,
  });

  final RoomPart part;
  final String label;
  final Color? colour;
  final WallPattern pattern;
  final FloorPattern floorPattern;

  static RoomStyle? fromStored(Object? value, RoomPart part) {
    for (final s in values) {
      if (s.name == value && s.part == part) return s;
    }
    return null;
  }
}

/// How many colours each piece comes in: its own, and turned round the
/// colour wheel in five steps.
const pieceColours = 6;

/// The hue turn, in degrees, for colour [n] of a piece.
double pieceHue(int n) => (n % pieceColours) * 60.0;

/// One piece in the room: what it is, the spot it stands on (in room units)
/// and its colour.
@immutable
class Placed {
  const Placed(this.furniture, this.at, {this.colour = 0});

  final Furniture furniture;
  final Offset at;

  /// 0 is the piece's own colours; see [pieceHue].
  final int colour;

  /// Where it's drawn, in room units.
  Rect get bounds => furniture.box.shift(at);

  /// How far forward it stands: lower on the floor is nearer.
  double get depth => at.dy + furniture.box.bottom;

  Placed movedTo(Offset to) => Placed(furniture, furniture.fit(to), colour: colour);

  Placed coloured(int n) => Placed(furniture, at, colour: n % pieceColours);

  Map<String, Object> toMap() => {
    'f': furniture.name,
    'x': (at.dx * 10).round() / 10,
    'y': (at.dy * 10).round() / 10,
    if (colour != 0) 'c': colour,
  };

  static Placed? fromMap(Object? data) {
    if (data is! Map) return null;
    final f = Furniture.fromStored(data['f']);
    final x = data['x'], y = data['y'];
    if (f == null || x is! num || y is! num) return null;
    final c = data['c'];
    return Placed(f, f.fit(Offset(x.toDouble(), y.toDouble())), colour: c is int ? c % pieceColours : 0);
  }

  @override
  bool operator ==(Object other) =>
      other is Placed && other.furniture == furniture && other.at == at && other.colour == colour;

  @override
  int get hashCode => Object.hash(furniture, at, colour);
}

/// What's in the room, where each piece stands, and its wallpaper, door and
/// floor.
@immutable
class RoomSetup {
  const RoomSetup([this.pieces = _starterPieces, this._styles = const {}]);

  /// You can own and place up to this many of one piece.
  static const maxCopies = 3;

  /// Everything in one room, all told.
  static const maxPieces = 40;

  static const _starterPieces = [
    Placed(Furniture.eggChair, Offset(68, 250)),
    Placed(Furniture.rock, Offset(112, 292)),
    Placed(Furniture.starfish, Offset(24, 297)),
    Placed(Furniture.scallop, Offset(334, 300)),
  ];

  /// The room every axolotl starts with.
  static const starter = RoomSetup();

  /// In the order they were put in.
  final List<Placed> pieces;
  final Map<RoomPart, RoomStyle> _styles;

  /// The first piece of the kind that goes in [slot], or null.
  Furniture? operator [](RoomSlot slot) {
    for (final p in pieces) {
      if (p.furniture.slot == slot) return p.furniture;
    }
    return null;
  }

  int count(Furniture f) => pieces.where((p) => p.furniture == f).length;

  bool has(Furniture f) => count(f) > 0;

  /// One more [f], at its usual spot, or beside the last one if that's taken.
  RoomSetup placing(Furniture f) {
    if (pieces.length >= maxPieces) return this;
    var at = f.home;
    final step = f.box.width * 0.6;
    for (var tries = 0; tries < maxCopies && pieces.any((p) => p.furniture == f && (p.at - at).distance < 4); tries++) {
      at = f.fit(at + Offset(at.dx + step > 340 ? -step * (tries + 1) : step, 0));
    }
    return RoomSetup([...pieces, Placed(f, f.fit(at))], _styles);
  }

  /// Takes the newest [f] out of the room.
  RoomSetup removing(Furniture f) {
    final i = pieces.lastIndexWhere((p) => p.furniture == f);
    return i < 0 ? this : removingAt(i);
  }

  RoomSetup removingAt(int i) => RoomSetup([...pieces]..removeAt(i), _styles);

  /// Everything of the kind that goes in [slot] out of the room.
  RoomSetup clearing(RoomSlot slot) => RoomSetup([
    for (final p in pieces)
      if (p.furniture.slot != slot) p,
  ], _styles);

  RoomSetup moving(int i, Offset to) => RoomSetup([...pieces]..[i] = pieces[i].movedTo(to), _styles);

  RoomSetup colouring(int i, int colour) => RoomSetup([...pieces]..[i] = pieces[i].coloured(colour), _styles);

  /// Every piece back at its usual spot, copies side by side, colours kept.
  RoomSetup tidied() {
    var room = RoomSetup(const [], _styles);
    for (final p in pieces) {
      room = room.placing(p.furniture);
      room = room.colouring(room.pieces.length - 1, p.colour);
    }
    return room;
  }

  /// Back to front: wall pieces, then rugs, then everything standing, the
  /// ones further back first.
  List<int> get drawOrder {
    int layer(Placed p) => switch (p.furniture.slot) {
      RoomSlot.wall => 0,
      RoomSlot.rug => 1,
      _ => 2,
    };
    // A cushion on a seat goes just in front of that seat, though its own
    // foot is further back; otherwise it would be hidden and out of reach.
    double depth(Placed p) {
      var d = p.depth;
      if (p.furniture.slot == RoomSlot.cushion) {
        for (final q in pieces) {
          if (q.furniture.slot == RoomSlot.seat && q.bounds.contains(p.at)) d = math.max(d, q.depth + 0.5);
        }
      }
      return d;
    }

    final order = List.generate(pieces.length, (i) => i);
    order.sort((a, b) {
      final pa = pieces[a], pb = pieces[b];
      final byLayer = layer(pa).compareTo(layer(pb));
      if (byLayer != 0) return byLayer;
      if (layer(pa) == 2) {
        final byDepth = depth(pa).compareTo(depth(pb));
        if (byDepth != 0) return byDepth;
      }
      return a.compareTo(b);
    });
    return order;
  }

  /// The piece under [point] (room units), front first, or null.
  int? pieceAt(Offset point) {
    for (final i in drawOrder.reversed) {
      if (pieces[i].bounds.inflate(4).contains(point)) return i;
    }
    return null;
  }

  /// The wallpaper, door or floor in use.
  RoomStyle style(RoomPart part) => _styles[part] ?? part.starter;

  bool hasStyle(RoomStyle s) => style(s.part) == s;

  RoomSetup styled(RoomStyle s) => RoomSetup(pieces, {..._styles, s.part: s});

  /// Stored as `{pieces: [{f: 'eggChair', x: 68, y: 250, c: 2}, ...],
  /// wallpaper: 'waves', door: ..., ground: ...}`. Rooms saved before pieces
  /// could move had one piece per slot (`{seat: 'eggChair', wall: null}`):
  /// a missing slot kept the starter piece and a null one was cleared on
  /// purpose. A missing or unknown style is the starter one.
  factory RoomSetup.fromMap(Object? data) {
    if (data is! Map) return starter;
    final styles = <RoomPart, RoomStyle>{
      for (final part in RoomPart.values) part: ?RoomStyle.fromStored(data[part.name], part),
    };
    final stored = data['pieces'];
    if (stored is List) {
      final pieces = <Placed>[];
      for (final raw in stored) {
        final p = Placed.fromMap(raw);
        if (p != null &&
            pieces.length < maxPieces &&
            pieces.where((q) => q.furniture == p.furniture).length < maxCopies) {
          pieces.add(p);
        }
      }
      return RoomSetup(pieces, styles);
    }
    // The older one-piece-per-slot room, plus the shell and starfish that
    // used to be painted on every floor.
    final pieces = <Placed>[];
    for (final slot in const [RoomSlot.wall, RoomSlot.rug, RoomSlot.seat, RoomSlot.floor, RoomSlot.cushion]) {
      final f = data.containsKey(slot.name) ? Furniture.fromStored(data[slot.name]) : starter[slot];
      if (f != null && f.slot == slot) pieces.add(Placed(f, f.home));
    }
    pieces
      ..add(const Placed(Furniture.starfish, Offset(24, 297)))
      ..add(const Placed(Furniture.scallop, Offset(334, 300)));
    return RoomSetup(pieces, styles);
  }

  Map<String, Object> toMap() => {
    'pieces': [for (final p in pieces) p.toMap()],
    for (final part in RoomPart.values) part.name: style(part).name,
  };

  @override
  bool operator ==(Object other) =>
      other is RoomSetup &&
      listEquals(other.pieces, pieces) &&
      RoomPart.values.every((p) => other.style(p) == style(p));

  @override
  int get hashCode => Object.hash(Object.hashAll(pieces), Object.hashAll(RoomPart.values.map(style)));
}
