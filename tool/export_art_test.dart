// Draws the app's art to PNG files.
//
//   flutter test tool/export_art_test.dart
//
// - assets/furniture/<name>.png: the furniture sprites the room uses, made
//   only where a sprite is missing, so redrawn ones are never overwritten.
//   Set OVERWRITE_SPRITES=1 to remake them all from code.
// - design/figma/: every colour, every accessory, every piece of furniture
//   and the starter room, to drop into Figma.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_geometry.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/core/axo/axo_painter.dart';
import 'package:wellnessmate/core/theme/wm_palette.dart';
import 'package:wellnessmate/features/room/furniture.dart';
import 'package:wellnessmate/features/room/room_view.dart';

/// Pixels per room unit in the sprites.
const spriteScale = 4.0;

Future<void> savePng(String path, ui.Size size, void Function(ui.Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final image = await recorder.endRecording().toImage(size.width.round(), size.height.round());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('export art', (tester) async {
    final overwrite = Platform.environment['OVERWRITE_SPRITES'] == '1';
    final made = <String>[];
    await tester.runAsync(() async {
      for (final f in Furniture.values) {
        final size = ui.Size(f.box.width * spriteScale, f.box.height * spriteScale);
        final painter = FurniturePainter(f, WmPalette.ocean, AxoMorph.mist, staticOnly: true, fill: 1);
        final sprite = 'assets/furniture/${f.name}.png';
        if (overwrite || !File(sprite).existsSync()) {
          await savePng(sprite, size, (c) => painter.paint(c, size));
          made.add(sprite);
        }
        await savePng('design/figma/furniture/${f.name}.png', size, (c) => painter.paint(c, size));
      }

      const axoHeight = 900.0;
      const axoSize = ui.Size(axoHeight * AxoGeometry.width / AxoGeometry.height, axoHeight);
      for (final m in AxoMorph.values) {
        await savePng(
          'design/figma/colours/${m.name}.png',
          axoSize,
          (c) => paintAxo(c, axoSize, m, AxoOutfit.none, AxoPose.rest),
        );
      }
      // Accessories on the axolotl, with room above for tall hats.
      final roomy = ui.Size(axoSize.width, axoHeight * 1.2);
      for (final a in Accessory.values) {
        await savePng('design/figma/accessories/${a.name}.png', roomy, (c) {
          c.translate(0, axoHeight * 0.2);
          paintAxo(c, axoSize, AxoMorph.mist, AxoOutfit.none.wearing(a), AxoPose.rest);
        });
      }

      // Growing up, from a newborn to grown, side by side on a light
      // background, for the starter colours.
      const stages = [0.0, 0.35, 0.7, 1.0];
      const stageHeight = 500.0;
      const stageWidth = stageHeight * AxoGeometry.width / AxoGeometry.height;
      const stageSize = ui.Size(stageWidth, stageHeight);
      const growthSize = ui.Size(stageWidth * 4 + 120, stageHeight + 80);
      for (final m in [AxoMorph.blossom, AxoMorph.moss, AxoMorph.mist]) {
        await savePng('design/figma/growth/${m.name}.png', growthSize, (c) {
          c.drawRect(Offset.zero & growthSize, ui.Paint()..color = const ui.Color(0xFFEAF4FF));
          for (final (i, growth) in stages.indexed) {
            c.save();
            c.translate(40 + i * (stageWidth + 13), 40);
            paintAxo(
              c,
              stageSize,
              m,
              AxoOutfit.none,
              AxoPose.rest,
              growth: growth,
              shadow: const ui.Color(0x332F7BD6),
            );
            c.restore();
          }
        });
      }

      const roomSize = ui.Size(360 * 3, 300 * 3);
      await savePng('design/figma/room.png', roomSize, (c) {
        RoomPainter(
          palette: WmPalette.ocean,
          setup: RoomSetup.starter,
          morph: AxoMorph.mist,
          outfit: AxoOutfit.none,
          layout: RoomLayout.framed(roomSize),
          clock: const AlwaysStoppedAnimation(0),
        ).paint(c, roomSize);
      });
    });
    // ignore: avoid_print
    print(made.isEmpty ? 'No sprites were missing; none overwritten.' : 'Made: ${made.join(', ')}');
  });
}
