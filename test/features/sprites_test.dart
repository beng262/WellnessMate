import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/features/room/furniture.dart';

/// Checks the furniture sprites in assets/furniture/, so a redrawn one that
/// no longer fits its spot is caught before it looks squashed in the room.
void main() {
  for (final f in Furniture.values) {
    test('${f.name}.png fits its spot', () {
      final file = File(f.sprite);
      expect(file.existsSync(), isTrue, reason: '${f.sprite} is missing. Run: flutter test tool/export_art_test.dart');
      final bytes = file.readAsBytesSync();
      expect(
        bytes.length > 24 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47,
        isTrue,
        reason: '${f.sprite} is not a PNG. Export it from Figma as PNG.',
      );
      final header = ByteData.sublistView(bytes, 16, 24);
      final width = header.getUint32(0), height = header.getUint32(4);
      final want = f.box.width / f.box.height;
      final got = width / height;
      expect(
        (got - want).abs() / want,
        lessThan(0.03),
        reason:
            '${f.sprite} is ${width}x$height, but its spot is ${f.box.width.round()} by ${f.box.height.round()} '
            'room units (${(f.box.width * 4).round()}x${(f.box.height * 4).round()} px at 4x). '
            'Keep the frame size when redrawing, or update Furniture.${f.name}.box.',
      );
      expect(
        width,
        greaterThanOrEqualTo(f.box.width * 2),
        reason: '${f.sprite} is too small to stay sharp; export at 4x.',
      );
    });
  }
}
