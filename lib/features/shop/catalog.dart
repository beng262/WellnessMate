import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/providers.dart';
import '../goals/goal.dart';
import '../goals/goal_repository.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import '../room/furniture.dart';
import 'drops.dart';

final _dropCount = NumberFormat.decimalPattern();

/// A number of drops as shown: 1,500.
String dropsText(int drops) => _dropCount.format(drops);

/// Drops are earned by finishing goals and spent in the market. The welcome
/// gift buys one thing on the first day.
const welcomeDrops = 1000;

/// A colour other than the one chosen at sign-up; patterned ones cost more.
const morphPrice = 1500;
const fancyMorphPrice = 3000;

/// One paint colour, for any part.
const paintPrice = 300;

/// Every colour for one kind of furniture: half the piece's price, never
/// less than this.
const minColourKitPrice = 300;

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
  windows('Windows'),
  doors('Doors'),
  floors('Floors');

  const ShopTab(this.label);

  final String label;

  /// Shows the whole room instead of a close-up of the axolotl.
  bool get showsRoom => index >= ShopTab.room.index;
}

/// Something in the shop: a colour, a paint, something to wear, furniture
/// or its colours, or a wallpaper, door or floor.
class ShopItem {
  const ShopItem._(
    this.id,
    this.name,
    this.price,
    this.tab, {
    this.morph,
    this.paint,
    this.accessory,
    this.furniture,
    this.colours,
    this.style,
  });

  final String id;
  final String name;

  /// In drops. Free things are owned from the start.
  final int price;
  final ShopTab tab;
  final AxoMorph? morph;
  final AxoPaint? paint;
  final Accessory? accessory;
  final Furniture? furniture;

  /// Every colour for one kind of furniture.
  final Furniture? colours;
  final RoomStyle? style;

  /// Lives in the room rather than on the axolotl.
  bool get forRoom => furniture != null || colours != null || style != null;

  bool get free => price == 0;

  /// After this many days of showing up, it's a gift: free to keep.
  int? get giftAt => showUpGifts[id];

  /// A gift for showing up. Gifts are special: never sold, only earned.
  bool get gift => giftAt != null;
}

/// Gifts for showing up, by how many days you've done something (or rested
/// on purpose), all time. A missed day never takes one away, and there's
/// nothing to lose by stopping: they reward the habit, not the app.
const showUpGifts = {
  'room:heartPillow': 3,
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
  Accessory.bow: 600,
  Accessory.sprout: 800,
  Accessory.partyHat: 1000,
  Accessory.beanie: 1200,
  Accessory.flowerCrown: 1500,
  Accessory.sunHat: 1800,
  Accessory.headphones: 2200,
  Accessory.crown: 4000,
  Accessory.roundGlasses: 900,
  Accessory.heartGlasses: 1200,
  Accessory.sunglasses: 1500,
  Accessory.bowTie: 700,
  Accessory.bandana: 900,
  Accessory.scarf: 1100,
  Accessory.catEars: 900,
  Accessory.halo: 1600,
  Accessory.wizardHat: 2000,
  Accessory.flowerClip: 700,
  Accessory.starGlasses: 1300,
  Accessory.catEyeGlasses: 1100,
  Accessory.goggles: 1000,
  Accessory.monocle: 1400,
  Accessory.pearls: 1500,
  Accessory.lei: 1200,
  Accessory.medal: 1800,
  Accessory.spots: 800,
  Accessory.freckles: 600,
  Accessory.stars: 1600,
};

const _furniturePrices = {
  Furniture.eggChair: 0,
  Furniture.shellChair: 1600,
  Furniture.beanBag: 1200,
  Furniture.rock: 0,
  Furniture.seaweed: 800,
  Furniture.coralReef: 1100,
  Furniture.chest: 2200,
  Furniture.portrait: 700,
  Furniture.shelf: 900,
  Furniture.clock: 1200,
  Furniture.stripeRug: 600,
  Furniture.shellRug: 1000,
  Furniture.cloudSofa: 2400,
  Furniture.hammock: 1800,
  Furniture.plantPot: 700,
  Furniture.floorLamp: 1500,
  Furniture.sandcastle: 900,
  Furniture.bubbleJar: 1000,
  Furniture.shellMirror: 1300,
  Furniture.starPoster: 800,
  Furniture.wallPlant: 1100,
  Furniture.starRug: 1400,
  Furniture.wavePainting: 1100,
  Furniture.wallStarfish: 700,
  Furniture.moonLight: 1300,
  Furniture.anchorSign: 900,
  Furniture.puffPillow: 400,
  Furniture.heartPillow: 600,
  Furniture.starPillow: 600,
  Furniture.shellPillow: 700,
  Furniture.clamBed: 2400,
  Furniture.cloudBed: 2800,
  Furniture.starBed: 3200,
  // The shells that start on the floor are free; buy more to scatter.
  Furniture.scallop: 0,
  Furniture.starfish: 0,
  Furniture.conch: 300,
  Furniture.sandDollar: 300,
  Furniture.pouf: 1400,
  Furniture.fishBowl: 1600,
  Furniture.lighthouseLamp: 1800,
  Furniture.teaTable: 1300,
  Furniture.octopusPlush: 1200,
  Furniture.pearlLamp: 1500,
  Furniture.shellGarland: 900,
  Furniture.lifeRing: 800,
  Furniture.bubbleRug: 1100,
  Furniture.bubbleBed: 3600,
};

const _stylePrices = {
  RoomStyle.stripes: 0,
  RoomStyle.bubbles: 600,
  RoomStyle.waves: 900,
  RoomStyle.scales: 900,
  RoomStyle.gingham: 900,
  RoomStyle.lilacStripes: 700,
  RoomStyle.starry: 1500,
  RoomStyle.peachStripes: 700,
  RoomStyle.mintDots: 900,
  RoomStyle.sweethearts: 1100,
  RoomStyle.cloudySky: 1200,
  RoomStyle.kelpForest: 1300,
  RoomStyle.diamonds: 1100,
  RoomStyle.cabinWood: 1400,
  RoomStyle.porthole: 0,
  RoomStyle.archWindow: 1500,
  RoomStyle.pictureWindow: 1800,
  RoomStyle.twinPortholes: 1600,
  RoomStyle.starWindow: 2000,
  RoomStyle.heartWindow: 2000,
  RoomStyle.flowerWindow: 2200,
  RoomStyle.blueDoor: 0,
  RoomStyle.coralDoor: 800,
  RoomStyle.kelpDoor: 800,
  RoomStyle.sunnyDoor: 800,
  RoomStyle.lilacDoor: 800,
  RoomStyle.woodDoor: 1200,
  RoomStyle.oceanFloor: 0,
  RoomStyle.sandFloor: 700,
  RoomStyle.pinkSand: 700,
  RoomStyle.seafoamFloor: 700,
  RoomStyle.lilacFloor: 700,
  RoomStyle.deepFloor: 1200,
  RoomStyle.starryFloor: 1800,
  RoomStyle.galaxyFloor: 2200,
  RoomStyle.candyFloor: 1500,
  RoomStyle.checkerFloor: 1500,
  RoomStyle.rainbowFloor: 2000,
  RoomStyle.peachFloor: 700,
  RoomStyle.lemonFloor: 700,
  RoomStyle.woodFloor: 1500,
  RoomStyle.mintTiles: 1300,
  RoomStyle.pebblePath: 1400,
  RoomStyle.heartFloor: 1600,
  RoomStyle.rippleFloor: 1300,
};

ShopTab _tabForStyle(RoomPart part) => switch (part) {
  RoomPart.wallpaper => ShopTab.wallpaper,
  RoomPart.window => ShopTab.windows,
  RoomPart.door => ShopTab.doors,
  RoomPart.ground => ShopTab.floors,
};

ShopTab _tabFor(AxoSlot slot) => switch (slot) {
  AxoSlot.head => ShopTab.hats,
  AxoSlot.face => ShopTab.glasses,
  AxoSlot.neck => ShopTab.neckwear,
  AxoSlot.skin => ShopTab.markings,
};

/// Everything in the shop's grids, in the order it's shown.
final List<ShopItem> shopItems = [
  for (final m in AxoMorph.values)
    ShopItem._('morph:${m.name}', m.label, m.fancy ? fancyMorphPrice : morphPrice, ShopTab.colours, morph: m),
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

/// Paint colours, each bought once for every part; shown in the Paint tab.
final List<ShopItem> paintItems = [
  for (final p in AxoPaint.values) ShopItem._('paint:${p.name}', p.label, paintPrice, ShopTab.paint, paint: p),
];

/// The colours for each kind of furniture, bought from the room.
final List<ShopItem> colourKits = [
  for (final f in Furniture.values)
    ShopItem._(
      'tint:${f.name}',
      '${f.label} colours',
      math.max(minColourKitPrice, (_furniturePrices[f]! / 2 / 50).round() * 50),
      f.slot == RoomSlot.wall ? ShopTab.wallDecor : ShopTab.room,
      colours: f,
    ),
];

final Map<String, ShopItem> _byId = {
  for (final i in [...shopItems, ...paintItems, ...colourKits]) i.id: i,
};

/// The item with [id]. A second or third copy of a piece (`room:rock#2`)
/// is the same item.
ShopItem? shopItem(String id) => _byId[id] ?? _byId[id.split('#').first];

ShopItem? itemForMorph(AxoMorph m) => _byId['morph:${m.name}'];
ShopItem itemForPaint(AxoPaint p) => _byId['paint:${p.name}']!;
ShopItem itemForFurniture(Furniture f) => _byId['room:${f.name}']!;
ShopItem coloursFor(Furniture f) => _byId['tint:${f.name}']!;

/// Free, the colour chosen at sign-up, a gift already earned by [shownUp]
/// days, or bought. (A gift bought before gifts stopped being sold is kept.)
bool owns(UserProfile profile, ShopItem item, {int shownUp = 0}) =>
    item.free ||
    (item.morph != null && item.morph == profile.baseMorph) ||
    shownUp >= (item.giftAt ?? 1 << 30) ||
    profile.owned.contains(item.id);

/// How many of [f] can be in the room: one bought, plus any more copies
/// bought, up to [RoomSetup.maxCopies]. Free pieces and earned gifts come
/// as many times as that.
int copiesOwned(UserProfile profile, Furniture f, {int shownUp = 0}) {
  final item = itemForFurniture(f);
  if (item.free) return RoomSetup.maxCopies;
  if (!owns(profile, item, shownUp: shownUp)) return 0;
  if (item.gift) return RoomSetup.maxCopies;
  return 1 + [for (var n = 2; n <= RoomSetup.maxCopies; n++) '${item.id}#$n'].where(profile.owned.contains).length;
}

/// The id the next copy of [f] is bought under.
String nextCopyId(UserProfile profile, Furniture f, {int shownUp = 0}) {
  final item = itemForFurniture(f);
  final n = copiesOwned(profile, f, shownUp: shownUp);
  return n == 0 ? item.id : '${item.id}#${n + 1}';
}

/// Whether [f] can be painted colour [colour]: its own colour always, the
/// others once its colours are bought.
bool canColour(UserProfile profile, Furniture f, int colour) =>
    colour % pieceColours == 0 || profile.owned.contains(coloursFor(f).id);

/// Whether [paint] can be used: bought, or already on from before paint
/// cost anything.
bool ownsPaint(UserProfile profile, AxoPaint paint) =>
    profile.owned.contains(itemForPaint(paint).id) || AxoPart.values.any((p) => profile.outfit.paintOf(p) == paint);

/// What's left to spend: the welcome gift, [dropsPerGoal] for every goal
/// finished (at most [paidGoalsADay] a day count), and drops [granted] for
/// videos or packs, less what's been bought. Worked out from the records
/// each time, so it can't drift; never shown below zero.
int dropsBalance({required int earned, required Iterable<String> owned, int granted = 0}) {
  // Gifts are never sold, so one bought back when they were is paid back.
  int cost(String id) {
    final item = shopItem(id);
    return item == null || item.gift ? 0 : item.price;
  }

  final spent = owned.fold(0, (total, id) => total + cost(id));
  return math.max(0, welcomeDrops + earned + granted - spent);
}

/// The drops balance, or null while it's loading.
final dropsProvider = Provider<int?>((ref) {
  final profile = ref.watch(profileProvider).value;
  final stats = ref.watch(petStatsProvider).value;
  final grants = ref.watch(dropGrantsProvider);
  // Still loading. (If the grants can't be read at all, the balance goes
  // without them rather than locking the market.)
  if (profile == null || stats == null || grants.isLoading && !grants.hasValue) return null;
  final granted = grants.value?.fold(0, (total, g) => total + g.amount) ?? 0;
  return dropsBalance(earned: stats.dropsEarned, owned: profile.owned, granted: granted);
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
