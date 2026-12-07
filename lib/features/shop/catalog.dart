import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/providers.dart';
import '../goals/goal_repository.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import '../room/furniture.dart';

/// Drops are earned by finishing goals and spent in the shop.
const welcomeDrops = 100;
const dropsPerGoal = 10;

enum ShopTab {
  colours('Colours'),

  /// Not things to buy: painting the gills, tail, eyes and so on.
  paint('Paint'),
  markings('Markings'),
  hats('Hats'),
  glasses('Glasses'),
  neckwear('Neckwear'),
  room('Furniture'),
  wallDecor('Wall decor'),
  wallpaper('Wallpaper'),
  doors('Doors'),
  floors('Floors');

  const ShopTab(this.label);

  final String label;

  /// Shows the whole room instead of a close-up of the axolotl.
  bool get showsRoom => index >= ShopTab.room.index;
}

/// Something in the shop: a colour, something to wear, furniture, or a
/// wallpaper, door or floor.
class ShopItem {
  const ShopItem._(this.id, this.name, this.price, this.tab, {this.morph, this.accessory, this.furniture, this.style});

  final String id;
  final String name;

  /// In drops. Free things are owned from the start.
  final int price;
  final ShopTab tab;
  final AxoMorph? morph;
  final Accessory? accessory;
  final Furniture? furniture;
  final RoomStyle? style;

  /// Lives in the room rather than on the axolotl.
  bool get forRoom => furniture != null || style != null;

  bool get free => price == 0;

  /// After this many days of showing up, it's a gift: free to keep.
  int? get giftAt => showUpGifts[id];
}

/// Gifts for showing up, by how many days you've done something (or rested
/// on purpose), all time. A missed day never takes one away, and there's
/// nothing to lose by stopping: they reward the habit, not the app.
const showUpGifts = {
  'room:puffPillow': 3,
  'room:starPillow': 7,
  'look:starryFloor': 14,
  'wear:flowerClip': 21,
  'room:moonLight': 30,
  'look:galaxyFloor': 45,
  'wear:medal': 60,
  'wear:crown': 100,
};

/// The gifts earned by [shownUp] days, in the order they come.
List<ShopItem> giftsEarned(int shownUp) => [
  for (final MapEntry(key: id, value: days) in showUpGifts.entries)
    if (shownUp >= days) ?shopItem(id),
];

/// The next gift to come, and the day count it comes at.
(ShopItem, int)? nextGift(int shownUp) {
  for (final MapEntry(key: id, value: days) in showUpGifts.entries) {
    final item = shopItem(id);
    if (shownUp < days && item != null) return (item, days);
  }
  return null;
}

const _accessoryPrices = {
  Accessory.bow: 60,
  Accessory.sprout: 80,
  Accessory.partyHat: 100,
  Accessory.beanie: 120,
  Accessory.flowerCrown: 150,
  Accessory.sunHat: 180,
  Accessory.headphones: 220,
  Accessory.crown: 400,
  Accessory.roundGlasses: 90,
  Accessory.heartGlasses: 120,
  Accessory.sunglasses: 150,
  Accessory.bowTie: 70,
  Accessory.bandana: 90,
  Accessory.scarf: 110,
  Accessory.catEars: 90,
  Accessory.halo: 160,
  Accessory.wizardHat: 200,
  Accessory.flowerClip: 70,
  Accessory.starGlasses: 130,
  Accessory.catEyeGlasses: 110,
  Accessory.goggles: 100,
  Accessory.monocle: 140,
  Accessory.pearls: 150,
  Accessory.lei: 120,
  Accessory.medal: 180,
  Accessory.spots: 80,
  Accessory.freckles: 60,
  Accessory.stars: 160,
};

const _furniturePrices = {
  Furniture.eggChair: 0,
  Furniture.shellChair: 160,
  Furniture.beanBag: 120,
  Furniture.rock: 0,
  Furniture.seaweed: 80,
  Furniture.coralReef: 110,
  Furniture.chest: 220,
  Furniture.portrait: 70,
  Furniture.shelf: 90,
  Furniture.clock: 120,
  Furniture.stripeRug: 60,
  Furniture.shellRug: 100,
  Furniture.cloudSofa: 240,
  Furniture.hammock: 180,
  Furniture.plantPot: 70,
  Furniture.floorLamp: 150,
  Furniture.sandcastle: 90,
  Furniture.bubbleJar: 100,
  Furniture.shellMirror: 130,
  Furniture.starPoster: 80,
  Furniture.wallPlant: 110,
  Furniture.starRug: 140,
  Furniture.wavePainting: 110,
  Furniture.wallStarfish: 70,
  Furniture.moonLight: 130,
  Furniture.anchorSign: 90,
  Furniture.puffPillow: 40,
  Furniture.heartPillow: 60,
  Furniture.starPillow: 60,
  Furniture.shellPillow: 70,
};

const _stylePrices = {
  RoomStyle.stripes: 0,
  RoomStyle.bubbles: 60,
  RoomStyle.waves: 90,
  RoomStyle.scales: 90,
  RoomStyle.gingham: 90,
  RoomStyle.lilacStripes: 70,
  RoomStyle.starry: 150,
  RoomStyle.blueDoor: 0,
  RoomStyle.coralDoor: 80,
  RoomStyle.kelpDoor: 80,
  RoomStyle.sunnyDoor: 80,
  RoomStyle.lilacDoor: 80,
  RoomStyle.woodDoor: 120,
  RoomStyle.oceanFloor: 0,
  RoomStyle.sandFloor: 70,
  RoomStyle.pinkSand: 70,
  RoomStyle.seafoamFloor: 70,
  RoomStyle.lilacFloor: 70,
  RoomStyle.deepFloor: 120,
  RoomStyle.starryFloor: 180,
  RoomStyle.galaxyFloor: 220,
  RoomStyle.candyFloor: 150,
  RoomStyle.checkerFloor: 150,
  RoomStyle.rainbowFloor: 200,
};

ShopTab _tabForStyle(RoomPart part) => switch (part) {
  RoomPart.wallpaper => ShopTab.wallpaper,
  RoomPart.door => ShopTab.doors,
  RoomPart.ground => ShopTab.floors,
};

ShopTab _tabFor(AxoSlot slot) => switch (slot) {
  AxoSlot.head => ShopTab.hats,
  AxoSlot.face => ShopTab.glasses,
  AxoSlot.neck => ShopTab.neckwear,
  AxoSlot.skin => ShopTab.markings,
};

/// Everything in the shop, in the order it's shown.
final List<ShopItem> shopItems = [
  for (final m in AxoMorph.starters) ShopItem._('morph:${m.name}', m.label, 0, ShopTab.colours, morph: m),
  for (final a in Accessory.values)
    ShopItem._('wear:${a.name}', a.label, _accessoryPrices[a]!, _tabFor(a.slot), accessory: a),
  for (final f in Furniture.values)
    ShopItem._(
      'room:${f.name}',
      f.label,
      _furniturePrices[f]!,
      f.slot == RoomSlot.wall ? ShopTab.wallDecor : ShopTab.room,
      furniture: f,
    ),
  for (final s in RoomStyle.values)
    ShopItem._('look:${s.name}', s.label, _stylePrices[s]!, _tabForStyle(s.part), style: s),
];

final Map<String, ShopItem> _byId = {for (final i in shopItems) i.id: i};

ShopItem? shopItem(String id) => _byId[id];

ShopItem? itemForMorph(AxoMorph m) => _byId['morph:${m.name}'];

/// Free, a gift already earned by [shownUp] days, or bought.
bool owns(UserProfile profile, ShopItem item, {int shownUp = 0}) =>
    item.free || shownUp >= (item.giftAt ?? 1 << 30) || profile.owned.contains(item.id);

/// What's left to spend: the welcome gift plus [dropsPerGoal] for every goal
/// ever finished, less what's been bought. Worked out from the records each
/// time, so it can't drift; never shown below zero.
int dropsBalance({required int goalsDone, required Iterable<String> owned, int shownUp = 0}) {
  // A gift bought before it was earned is paid back once it's earned.
  bool gifted(ShopItem item) => shownUp >= (item.giftAt ?? 1 << 30);
  final spent = owned.map(shopItem).fold(0, (total, item) => total + (item == null || gifted(item) ? 0 : item.price));
  return math.max(0, welcomeDrops + goalsDone * dropsPerGoal - spent);
}

/// The drops balance, or null while it's loading.
final dropsProvider = Provider<int?>((ref) {
  final profile = ref.watch(profileProvider).value;
  final stats = ref.watch(petStatsProvider).value;
  if (profile == null || stats == null) return null;
  return dropsBalance(goalsDone: stats.goalsDone, owned: profile.owned, shownUp: stats.activeDays);
});

/// Whether the shop has been opened on this device, so the drops can hint
/// at it until then.
final shopVisitedProvider = NotifierProvider<ShopVisited, bool>(ShopVisited.new);

class ShopVisited extends Notifier<bool> {
  static const _key = 'shop_visited';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  void markVisited() {
    if (state) return;
    state = true;
    ref.read(sharedPreferencesProvider).setBool(_key, true);
  }
}
