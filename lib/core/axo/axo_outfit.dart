import 'package:flutter/foundation.dart';
import 'dart:ui' show Color;

/// Where on the axolotl something is worn. One thing per place.
enum AxoSlot {
  head('Hats'),
  face('Glasses'),
  neck('Neckwear'),

  /// Spots, freckles and stars, drawn on the skin and clipped to it.
  skin('Markings');

  const AxoSlot(this.label);

  final String label;
}

/// Things the axolotl can wear.
enum Accessory {
  bow(AxoSlot.head, 'Bow'),
  sprout(AxoSlot.head, 'Sprout'),
  flowerCrown(AxoSlot.head, 'Flower crown'),
  beanie(AxoSlot.head, 'Beanie'),
  partyHat(AxoSlot.head, 'Party hat'),
  sunHat(AxoSlot.head, 'Sun hat'),
  headphones(AxoSlot.head, 'Headphones'),
  crown(AxoSlot.head, 'Crown'),
  roundGlasses(AxoSlot.face, 'Round glasses'),
  heartGlasses(AxoSlot.face, 'Heart glasses'),
  sunglasses(AxoSlot.face, 'Sunglasses'),
  bowTie(AxoSlot.neck, 'Bow tie'),
  bandana(AxoSlot.neck, 'Bandana'),
  scarf(AxoSlot.neck, 'Scarf'),
  catEars(AxoSlot.head, 'Cat ears'),
  halo(AxoSlot.head, 'Halo'),
  wizardHat(AxoSlot.head, 'Wizard hat'),
  flowerClip(AxoSlot.head, 'Flower clip'),
  starGlasses(AxoSlot.face, 'Star glasses'),
  catEyeGlasses(AxoSlot.face, 'Cat-eye glasses'),
  goggles(AxoSlot.face, 'Swim goggles'),
  monocle(AxoSlot.face, 'Monocle'),
  pearls(AxoSlot.neck, 'Pearl necklace'),
  lei(AxoSlot.neck, 'Flower lei'),
  medal(AxoSlot.neck, 'Gold medal'),
  spots(AxoSlot.skin, 'Spots'),
  freckles(AxoSlot.skin, 'Freckles'),
  stars(AxoSlot.skin, 'Starry skin');

  const Accessory(this.slot, this.label);

  final AxoSlot slot;
  final String label;

  static Accessory? fromStored(Object? value) {
    for (final a in values) {
      if (a.name == value) return a;
    }
    return null;
  }
}

/// Parts of the axolotl that can be painted a colour of their own. The
/// gills are the frilly "ears" on each side of the head.
enum AxoPart {
  gills('Gills'),
  tail('Tail'),
  eyes('Eyes'),
  blush('Blush'),
  mouth('Mouth'),
  tongue('Tongue'),
  markings('Markings');

  const AxoPart(this.label);

  final String label;
}

/// The paint pot: colours a part can be painted. The first ones are from the
/// original pink and green designs.
enum AxoPaint {
  ink('Ink', Color(0xFF16141C)),
  plum('Plum', Color(0xFF423849)),
  grape('Grape', Color(0xFF7E5BC4)),
  lavender('Lavender', Color(0xFFB4A8FA)),
  ocean('Ocean', Color(0xFF3E7FD6)),
  sky('Sky', Color(0xFF83BDFF)),
  forest('Forest', Color(0xFF3F6257)),
  sage('Sage', Color(0xFF668F83)),
  seafoam('Seafoam', Color(0xFF6DBCA4)),
  sunshine('Sunshine', Color(0xFFFFD45C)),
  coral('Coral', Color(0xFFFF8A65)),
  rose('Rose', Color(0xFFFFA4D2)),
  pink('Hot pink', Color(0xFFFF6BB7)),
  magenta('Magenta', Color(0xFFFF0C88)),
  cocoa('Cocoa', Color(0xFF8D6E63)),
  cream('Cream', Color(0xFFFFF6E5)),
  navy('Navy', Color(0xFF2A3878)),
  teal('Teal', Color(0xFF26A39A)),
  mint('Mint', Color(0xFF8ED7B7)),
  lemon('Lemon', Color(0xFFFFF08A)),
  peach('Peach', Color(0xFFFFC2A6)),
  cherry('Cherry', Color(0xFFE0393E)),
  berry('Berry', Color(0xFFC2185B)),
  snow('Snow', Color(0xFFFFFFFF));

  const AxoPaint(this.label, this.color);

  final String label;
  final Color color;

  static AxoPaint? fromStored(Object? value) {
    for (final p in values) {
      if (p.name == value) return p;
    }
    return null;
  }
}

/// How the axolotl looks beyond its colour: what it's wearing, and any parts
/// painted a colour of their own.
@immutable
class AxoOutfit {
  const AxoOutfit([this._items = const {}, this._paint = const {}]);

  static const none = AxoOutfit();

  final Map<AxoSlot, Accessory> _items;
  final Map<AxoPart, AxoPaint> _paint;

  Accessory? operator [](AxoSlot slot) => _items[slot];

  Iterable<Accessory> get items => _items.values;

  bool get isEmpty => _items.isEmpty && _paint.isEmpty;

  bool wears(Accessory a) => _items[a.slot] == a;

  /// Puts [a] on, replacing whatever was in its place.
  AxoOutfit wearing(Accessory a) => AxoOutfit({..._items, a.slot: a}, _paint);

  /// Takes off whatever is in [slot].
  AxoOutfit without(AxoSlot slot) => AxoOutfit({..._items}..remove(slot), _paint);

  /// The paint on [part], or null if it has its colour's own.
  AxoPaint? paintOf(AxoPart part) => _paint[part];

  bool get painted => _paint.isNotEmpty;

  /// Paints [part]; null gives it back its colour's own.
  AxoOutfit painting(AxoPart part, AxoPaint? paint) =>
      AxoOutfit(_items, paint == null ? ({..._paint}..remove(part)) : {..._paint, part: paint});

  /// Every part back to its colour's own.
  AxoOutfit unpainted() => AxoOutfit(_items);

  /// Just the paint, wearing nothing: for showing one thing on its own.
  AxoOutfit get paintOnly => AxoOutfit(const {}, _paint);

  /// Stored as `{head: 'bow', face: null, neck: 'scarf', skin: null,
  /// paint: {gills: 'sage', tail: null, ...}}`.
  factory AxoOutfit.fromMap(Object? data) {
    if (data is! Map) return none;
    final items = <AxoSlot, Accessory>{};
    for (final slot in AxoSlot.values) {
      final a = Accessory.fromStored(data[slot.name]);
      if (a != null && a.slot == slot) items[slot] = a;
    }
    final paint = <AxoPart, AxoPaint>{};
    final stored = data['paint'];
    if (stored is Map) {
      for (final part in AxoPart.values) {
        final p = AxoPaint.fromStored(stored[part.name]);
        if (p != null) paint[part] = p;
      }
    }
    return AxoOutfit(items, paint);
  }

  Map<String, Object?> toMap() => {
    for (final slot in AxoSlot.values) slot.name: _items[slot]?.name,
    // Every part, so saving with a merge clears paint that was taken off.
    'paint': {for (final part in AxoPart.values) part.name: _paint[part]?.name},
  };

  @override
  bool operator ==(Object other) =>
      other is AxoOutfit && mapEquals(other._items, _items) && mapEquals(other._paint, _paint);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(_items.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAllUnordered(_paint.entries.map((e) => Object.hash(e.key, e.value))),
  );
}
