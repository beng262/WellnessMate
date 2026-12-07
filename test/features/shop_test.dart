import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/shop/catalog.dart';

void main() {
  test('every colour, accessory and piece of furniture is in the shop once', () {
    final ids = shopItems.map((i) => i.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(shopItems.where((i) => i.morph != null).map((i) => i.morph), AxoMorph.starters);
    expect(shopItems.where((i) => i.accessory != null).length, Accessory.values.length);
    expect(shopItems.where((i) => i.furniture != null).length, Furniture.values.length);
  });

  test('starter colours and the starter room are free; everything else costs drops', () {
    for (final item in shopItems) {
      final starter =
          (item.morph?.starter ?? false) ||
          item.furniture == Furniture.eggChair ||
          item.furniture == Furniture.rock ||
          (item.style != null && item.style == item.style!.part.starter);
      expect(item.free, starter, reason: item.id);
    }
  });

  test('drops: a welcome gift, ten per goal, less what was bought', () {
    expect(dropsBalance(goalsDone: 0, owned: const []), welcomeDrops);
    expect(dropsBalance(goalsDone: 3, owned: const []), welcomeDrops + 30);
    expect(dropsBalance(goalsDone: 3, owned: const ['wear:bow']), welcomeDrops + 30 - 60);
    // Unknown ids (from a newer version, say) cost nothing here.
    expect(dropsBalance(goalsDone: 0, owned: const ['wear:jetpack']), welcomeDrops);
    // Never below zero, even if goals were un-ticked after shopping.
    expect(dropsBalance(goalsDone: 0, owned: const ['wear:crown']), 0);
  });

  test('free things are owned without buying them', () {
    const profile = UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist);
    expect(owns(profile, itemForMorph(AxoMorph.blossom)!), isTrue);
    expect(owns(profile, shopItem('wear:crown')!), isFalse);
    expect(
      owns(
        const UserProfile(name: 'B', petName: 'Pip', morph: AxoMorph.mist, owned: {'wear:crown'}),
        shopItem('wear:crown')!,
      ),
      isTrue,
    );
    // Only the three base colours are on offer.
    expect(itemForMorph(AxoMorph.galaxy), isNull);
  });
}
