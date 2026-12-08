import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/core/axo/axo_painter.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/goals/goal.dart';
import 'package:wellnessmate/features/journal/journal_entry.dart';
import 'package:wellnessmate/features/profile/user_profile.dart';

void main() {
  const today = '2026-11-29';

  group('Goal.fromMap', () {
    test('reads documents written by this version', () {
      final g = Goal.fromMap('g1', {
        'title': 'Walk',
        'repeatsDaily': true,
        'startDay': '2026-11-01',
        'completedOn': null,
        'archived': false,
      }, today: today);
      expect((g.title, g.repeatsDaily, g.startDay, g.completedOn), ('Walk', true, '2026-11-01', null));
    });

    test('reads documents written by the first version of the app', () {
      final created = Timestamp.fromDate(DateTime(2026, 10, 3, 9));
      final open = Goal.fromMap('g1', {'task_name': 'Go outside', 'isCompleted': false, 'date': created}, today: today);
      expect(
        (open.title, open.repeatsDaily, open.startDay, open.completedOn),
        ('Go outside', false, '2026-10-03', null),
      );

      final done = Goal.fromMap('g2', {
        'task_name': 'Start a book',
        'isCompleted': true,
        'isRepeating': true,
        'date': created,
        'completedAt': Timestamp.fromDate(DateTime(2026, 10, 5, 20)),
      }, today: today);
      expect((done.repeatsDaily, done.completedOn), (true, '2026-10-05'));
    });

    test('toMap writes the new field names so old documents get upgraded', () {
      final g = Goal.fromMap('g1', {'task_name': 'Go outside', 'isCompleted': false}, today: today);
      expect(g.toMap(), {
        'title': 'Go outside',
        'repeatsDaily': false,
        'startDay': today,
        'completedOn': null,
        'archived': false,
      });
    });
  });

  test('DayRecord ignores anything that is not id to title', () {
    final r = DayRecord.fromMap('2026-11-29', {
      'day': '2026-11-29',
      'done': {'a': 'Walk', 'b': 3},
    });
    expect(r.done, {'a': 'Walk'});
    expect(DayRecord.fromMap('2026-11-29', null).isActive, isFalse);
  });

  group('UserProfile.fromMap', () {
    test('maps the old axoColor values onto morphs', () {
      expect(UserProfile.fromMap({'name': 'B', 'axoColor': 'pink'}).morph, AxoMorph.blossom);
      expect(UserProfile.fromMap({'name': 'B', 'axoColor': 'purple'}).morph, AxoMorph.lilac);
      expect(UserProfile.fromMap({'name': 'B', 'axoColor': 'blue'}).morph, AxoMorph.mist);
    });

    test('fills in a pet name for older profiles', () {
      expect(UserProfile.fromMap({'name': 'B'}).petName, UserProfile.defaultPetName);
    });

    test('a stored morph wins over the old colour', () {
      expect(UserProfile.fromMap({'axoMorph': 'sunny', 'axoColor': 'pink'}).morph, AxoMorph.sunny);
    });
  });

  group('Mood', () {
    test('reads the image paths the first version stored', () {
      expect(Mood.fromStored('images/emojis/crying.png'), Mood.crying);
      expect(Mood.fromStored('loving'), Mood.loving);
      expect(Mood.fromStored('something else'), Mood.neutral);
    });

    test('every mood has a bundled face', () {
      for (final mood in Mood.values) {
        expect(mood.asset, startsWith('images/emojis/'));
      }
    });
  });

  test('unknown morphs fall back to Mist; grey, pink and green are the base colours', () {
    expect(AxoMorph.fromStored('nonsense'), AxoMorph.mist);
    expect(AxoMorph.starters, [AxoMorph.mist, AxoMorph.blossom, AxoMorph.moss]);
    // Older colours still read back.
    expect(AxoMorph.fromStored('galaxy'), AxoMorph.galaxy);
  });

  group('profile extras', () {
    test('old profiles get no outfit, the starter room and nothing bought', () {
      final p = UserProfile.fromMap({'name': 'B'});
      expect(p.outfit, AxoOutfit.none);
      expect(p.room, RoomSetup.starter);
      expect(p.owned, isEmpty);
    });

    test('outfit, room and purchases are read back', () {
      final p = UserProfile.fromMap({
        'name': 'B',
        'outfit': {'head': 'bow', 'face': null, 'neck': 'scarf'},
        'room': {'seat': 'beanBag', 'floor': null, 'wall': 'clock'},
        'owned': ['wear:bow', 'wear:scarf', 42],
      });
      expect(p.outfit[AxoSlot.head], Accessory.bow);
      expect(p.outfit[AxoSlot.face], isNull);
      expect(p.outfit[AxoSlot.neck], Accessory.scarf);
      expect(p.room[RoomSlot.seat], Furniture.beanBag);
      expect(p.room.has(Furniture.rock), isFalse, reason: 'cleared on purpose');
      // The shell and starfish that used to be painted on every floor are
      // pieces now.
      expect(p.room.has(Furniture.scallop) && p.room.has(Furniture.starfish), isTrue);
      expect(p.room[RoomSlot.wall], Furniture.clock);
      expect(p.room[RoomSlot.rug], isNull);
      expect(p.owned, {'wear:bow', 'wear:scarf'});
    });

    test('items in the wrong place, or unknown, are ignored', () {
      final outfit = AxoOutfit.fromMap({'head': 'scarf', 'face': 'nope'});
      expect(outfit.isEmpty, isTrue);
      final room = RoomSetup.fromMap({'seat': 'clock'});
      expect(room[RoomSlot.seat], isNull);
    });

    test('outfits and rooms survive a round trip', () {
      final outfit = AxoOutfit.none.wearing(Accessory.crown).wearing(Accessory.sunglasses);
      expect(AxoOutfit.fromMap(outfit.toMap()), outfit);
      expect(outfit.wearing(Accessory.bow)[AxoSlot.head], Accessory.bow);
      expect(outfit.without(AxoSlot.face)[AxoSlot.face], isNull);
      final room = RoomSetup.starter.placing(Furniture.clock).clearing(RoomSlot.floor);
      expect(RoomSetup.fromMap(room.toMap()), room);
    });
  });

  group('Paint and markings', () {
    test('markings are worn on the skin, alongside a hat', () {
      final outfit = AxoOutfit.none.wearing(Accessory.bow).wearing(Accessory.spots);
      expect(outfit[AxoSlot.skin], Accessory.spots);
      expect(outfit[AxoSlot.head], Accessory.bow);
      expect(outfit.wearing(Accessory.freckles)[AxoSlot.skin], Accessory.freckles);
    });

    test('paint survives a round trip, and changing clothes keeps it', () {
      final outfit = AxoOutfit.none
          .painting(AxoPart.gills, AxoPaint.sage)
          .painting(AxoPart.eyes, AxoPaint.sky)
          .wearing(Accessory.crown);
      expect(AxoOutfit.fromMap(outfit.toMap()), outfit);
      expect(outfit.without(AxoSlot.head).paintOf(AxoPart.gills), AxoPaint.sage);
      expect(outfit.paintOnly.items, isEmpty);
      expect(outfit.paintOnly.paintOf(AxoPart.eyes), AxoPaint.sky);
    });

    test('taking paint off writes every part, so a merged save clears it', () {
      final painted = AxoOutfit.none.painting(AxoPart.tail, AxoPaint.coral);
      final cleared = painted.painting(AxoPart.tail, null);
      expect(cleared.painted, isFalse);
      final paint = cleared.toMap()['paint']! as Map;
      expect(paint.keys, containsAll(AxoPart.values.map((p) => p.name)));
      expect(paint['tail'], isNull);
      expect(painted.unpainted().painted, isFalse);
    });

    test('unknown paint and parts are ignored', () {
      final outfit = AxoOutfit.fromMap({
        'paint': {'gills': 'glitter', 'wings': 'sage', 'tail': 'coral'},
      });
      expect(outfit.paintOf(AxoPart.gills), isNull);
      expect(outfit.paintOf(AxoPart.tail), AxoPaint.coral);
      expect(AxoOutfit.fromMap({'paint': 'pink'}).painted, isFalse);
    });

    test("a part's own colour comes from the morph", () {
      expect(ownColour(AxoMorph.blossom, AxoPart.gills), AxoMorph.blossom.gill);
      expect(ownColour(AxoMorph.blossom, AxoPart.eyes), AxoMorph.blossom.eye);
      expect(ownColour(AxoMorph.moss, AxoPart.tongue), AxoMorph.moss.tongue);
      // Morphs without their own eye colour keep the near-black eyes.
      expect(ownColour(AxoMorph.mist, AxoPart.eyes).computeLuminance(), lessThan(0.05));
    });
  });
}
