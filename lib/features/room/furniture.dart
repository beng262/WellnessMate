import 'dart:ui' show Color, Rect;

import 'package:flutter/foundation.dart';

/// Spots in the room that hold one piece of furniture each.
enum RoomSlot {
  seat('Seat'),
  floor('Floor'),
  wall('Wall'),
  rug('Rug'),

  /// A cushion on the seat, or on the floor when there's no seat.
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
  shellPillow(RoomSlot.cushion, 'Shell cushion', Rect.fromLTRB(-17, -15, 17, 15));

  const Furniture(this.slot, this.label, this.box, {this.themed = false});

  final RoomSlot slot;
  final String label;
  final Rect box;

  /// Drawn in Ocean Blue and white, and turned to each theme's colour.
  final bool themed;

  String get sprite => 'assets/furniture/$name.png';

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
  door('Door'),
  ground('Floor');

  const RoomPart(this.label);

  final String label;

  /// The free style every room starts with; it follows the theme.
  RoomStyle get starter => RoomStyle.values.firstWhere((s) => s.part == this);
}

/// The pattern on a wallpaper.
enum WallPattern { stripes, bubbles, waves, scales, stars, gingham }

/// The pattern on a floor. Patterns are drawn in perspective, packed close
/// at the back wall and spreading out towards the bottom of the screen.
enum FloorPattern { plain, stars, galaxy, dots, checker, rainbow }

/// A wallpaper, door or floor. [colour] is null for the ones that take the
/// theme's colour; the first of each part is the free starter.
enum RoomStyle {
  stripes(RoomPart.wallpaper, 'Soft stripes', pattern: WallPattern.stripes),
  bubbles(RoomPart.wallpaper, 'Bubbles', pattern: WallPattern.bubbles),
  waves(RoomPart.wallpaper, 'Seafoam waves', colour: Color(0xFFCDEEE4), pattern: WallPattern.waves),
  scales(RoomPart.wallpaper, 'Peach scales', colour: Color(0xFFFFE0D1), pattern: WallPattern.scales),
  gingham(RoomPart.wallpaper, 'Lemon gingham', colour: Color(0xFFFFF0C2), pattern: WallPattern.gingham),
  lilacStripes(RoomPart.wallpaper, 'Lilac stripes', colour: Color(0xFFE4DCFF), pattern: WallPattern.stripes),
  starry(RoomPart.wallpaper, 'Starry night', colour: Color(0xFF5A6BB0), pattern: WallPattern.stars),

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
  rainbowFloor(RoomPart.ground, 'Rainbow sand', colour: Color(0xFFFFD9D9), floorPattern: FloorPattern.rainbow);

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

/// What's in the room, and its wallpaper, door and floor.
@immutable
class RoomSetup {
  const RoomSetup([
    this._items = const {RoomSlot.seat: Furniture.eggChair, RoomSlot.floor: Furniture.rock},
    this._styles = const {},
  ]);

  /// The room every axolotl starts with.
  static const starter = RoomSetup();

  final Map<RoomSlot, Furniture> _items;
  final Map<RoomPart, RoomStyle> _styles;

  Furniture? operator [](RoomSlot slot) => _items[slot];

  bool has(Furniture f) => _items[f.slot] == f;

  RoomSetup placing(Furniture f) => RoomSetup({..._items, f.slot: f}, _styles);

  RoomSetup clearing(RoomSlot slot) => RoomSetup({..._items}..remove(slot), _styles);

  /// The wallpaper, door or floor in use.
  RoomStyle style(RoomPart part) => _styles[part] ?? part.starter;

  bool hasStyle(RoomStyle s) => style(s.part) == s;

  RoomSetup styled(RoomStyle s) => RoomSetup(_items, {..._styles, s.part: s});

  /// Stored as `{seat: 'eggChair', wall: null, ..., wallpaper: 'waves'}`.
  /// A missing slot keeps the starter piece; a null one was cleared on
  /// purpose. A missing or unknown style is the starter one.
  factory RoomSetup.fromMap(Object? data) {
    if (data is! Map) return starter;
    final items = <RoomSlot, Furniture>{};
    for (final slot in RoomSlot.values) {
      if (!data.containsKey(slot.name)) {
        final fallback = starter[slot];
        if (fallback != null) items[slot] = fallback;
        continue;
      }
      final f = Furniture.fromStored(data[slot.name]);
      if (f != null && f.slot == slot) items[slot] = f;
    }
    final styles = <RoomPart, RoomStyle>{
      for (final part in RoomPart.values) part: ?RoomStyle.fromStored(data[part.name], part),
    };
    return RoomSetup(items, styles);
  }

  Map<String, String?> toMap() => {
    for (final slot in RoomSlot.values) slot.name: _items[slot]?.name,
    for (final part in RoomPart.values) part.name: style(part).name,
  };

  @override
  bool operator ==(Object other) =>
      other is RoomSetup && mapEquals(other._items, _items) && RoomPart.values.every((p) => other.style(p) == style(p));

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(_items.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAll(RoomPart.values.map(style)),
  );
}
