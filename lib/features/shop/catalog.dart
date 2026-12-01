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
  hats('Hats'),
  glasses('Glasses'),
  neckwear('Neckwear'),
  room('Room');

  const ShopTab(this.label);

  final String label;
}

/// Something in the shop: a colour, something to wear, or furniture.
class ShopItem {
  const ShopItem._(this.id, this.name, this.price, this.tab, {this.morph, this.accessory, this.furniture});

  final String id;
  final String name;

  /// In drops. Free things are owned from the start.
  final int price;
  final ShopTab tab;
  final AxoMorph? morph;
  final Accessory? accessory;
  final Furniture? furniture;

  bool get free => price == 0;
}

const _morphPrices = {
  AxoMorph.coral: 120,
  AxoMorph.mint: 120,
  AxoMorph.sky: 150,
  AxoMorph.copper: 220,
  AxoMorph.snow: 220,
  AxoMorph.midnight: 300,
  AxoMorph.galaxy: 500,
};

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
};

ShopTab _tabFor(AxoSlot slot) => switch (slot) {
  AxoSlot.head => ShopTab.hats,
  AxoSlot.face => ShopTab.glasses,
  AxoSlot.neck => ShopTab.neckwear,
};

/// Everything in the shop, in the order it's shown.
final List<ShopItem> shopItems = [
  for (final m in AxoMorph.values)
    ShopItem._('morph:${m.name}', m.label, m.starter ? 0 : _morphPrices[m]!, ShopTab.colours, morph: m),
  for (final a in Accessory.values)
    ShopItem._('wear:${a.name}', a.label, _accessoryPrices[a]!, _tabFor(a.slot), accessory: a),
  for (final f in Furniture.values)
    ShopItem._('room:${f.name}', f.label, _furniturePrices[f]!, ShopTab.room, furniture: f),
];

final Map<String, ShopItem> _byId = {for (final i in shopItems) i.id: i};

ShopItem? shopItem(String id) => _byId[id];

ShopItem itemForMorph(AxoMorph m) => _byId['morph:${m.name}']!;

bool owns(UserProfile profile, ShopItem item) => item.free || profile.owned.contains(item.id);

/// What's left to spend: the welcome gift plus [dropsPerGoal] for every goal
/// ever finished, less what's been bought. Worked out from the records each
/// time, so it can't drift; never shown below zero.
int dropsBalance({required int goalsDone, required Iterable<String> owned}) {
  final spent = owned.map(shopItem).fold(0, (total, item) => total + (item?.price ?? 0));
  return math.max(0, welcomeDrops + goalsDone * dropsPerGoal - spent);
}

/// The drops balance, or null while it's loading.
final dropsProvider = Provider<int?>((ref) {
  final profile = ref.watch(profileProvider).value;
  final stats = ref.watch(petStatsProvider).value;
  if (profile == null || stats == null) return null;
  return dropsBalance(goalsDone: stats.goalsDone, owned: profile.owned);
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
