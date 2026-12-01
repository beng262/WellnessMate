import 'package:flutter/foundation.dart';

/// Spots in the room that hold one piece of furniture each.
enum RoomSlot {
  seat('Seat'),
  floor('Floor'),
  wall('Wall'),
  rug('Rug');

  const RoomSlot(this.label);

  final String label;
}

enum Furniture {
  eggChair(RoomSlot.seat, 'Egg chair'),
  shellChair(RoomSlot.seat, 'Shell chair'),
  beanBag(RoomSlot.seat, 'Bean bag'),
  rock(RoomSlot.floor, 'Pebble'),
  seaweed(RoomSlot.floor, 'Seaweed'),
  coralReef(RoomSlot.floor, 'Coral'),
  chest(RoomSlot.floor, 'Treasure chest'),
  shelf(RoomSlot.wall, 'Bookshelf'),
  portrait(RoomSlot.wall, 'Portrait'),
  clock(RoomSlot.wall, 'Clock'),
  stripeRug(RoomSlot.rug, 'Striped rug'),
  shellRug(RoomSlot.rug, 'Shell rug');

  const Furniture(this.slot, this.label);

  final RoomSlot slot;
  final String label;

  static Furniture? fromStored(Object? value) {
    for (final f in values) {
      if (f.name == value) return f;
    }
    return null;
  }
}

/// What's in the room.
@immutable
class RoomSetup {
  const RoomSetup([this._items = const {RoomSlot.seat: Furniture.eggChair, RoomSlot.floor: Furniture.rock}]);

  /// The room every axolotl starts with.
  static const starter = RoomSetup();

  final Map<RoomSlot, Furniture> _items;

  Furniture? operator [](RoomSlot slot) => _items[slot];

  bool has(Furniture f) => _items[f.slot] == f;

  RoomSetup placing(Furniture f) => RoomSetup({..._items, f.slot: f});

  RoomSetup clearing(RoomSlot slot) => RoomSetup({..._items}..remove(slot));

  /// Stored as `{seat: 'eggChair', wall: null, ...}`. A missing slot keeps
  /// the starter piece; a null one was cleared on purpose.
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
    return RoomSetup(items);
  }

  Map<String, String?> toMap() => {for (final slot in RoomSlot.values) slot.name: _items[slot]?.name};

  @override
  bool operator ==(Object other) => other is RoomSetup && mapEquals(other._items, _items);

  @override
  int get hashCode => Object.hashAllUnordered(_items.entries.map((e) => Object.hash(e.key, e.value)));
}
