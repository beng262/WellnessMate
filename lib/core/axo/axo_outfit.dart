import 'package:flutter/foundation.dart';

/// Where on the axolotl something is worn. One thing per place.
enum AxoSlot {
  head('Hats'),
  face('Glasses'),
  neck('Neckwear');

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
  scarf(AxoSlot.neck, 'Scarf');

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

/// What the axolotl is wearing right now.
@immutable
class AxoOutfit {
  const AxoOutfit([this._items = const {}]);

  static const none = AxoOutfit();

  final Map<AxoSlot, Accessory> _items;

  Accessory? operator [](AxoSlot slot) => _items[slot];

  Iterable<Accessory> get items => _items.values;

  bool get isEmpty => _items.isEmpty;

  bool wears(Accessory a) => _items[a.slot] == a;

  /// Puts [a] on, replacing whatever was in its place.
  AxoOutfit wearing(Accessory a) => AxoOutfit({..._items, a.slot: a});

  /// Takes off whatever is in [slot].
  AxoOutfit without(AxoSlot slot) => AxoOutfit({..._items}..remove(slot));

  /// Stored as `{head: 'bow', face: null, neck: 'scarf'}`.
  factory AxoOutfit.fromMap(Object? data) {
    if (data is! Map) return none;
    final items = <AxoSlot, Accessory>{};
    for (final slot in AxoSlot.values) {
      final a = Accessory.fromStored(data[slot.name]);
      if (a != null && a.slot == slot) items[slot] = a;
    }
    return AxoOutfit(items);
  }

  Map<String, String?> toMap() => {for (final slot in AxoSlot.values) slot.name: _items[slot]?.name};

  @override
  bool operator ==(Object other) => other is AxoOutfit && mapEquals(other._items, _items);

  @override
  int get hashCode => Object.hashAllUnordered(_items.entries.map((e) => Object.hash(e.key, e.value)));
}
