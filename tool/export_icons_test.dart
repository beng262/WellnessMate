// Draws the app icon and the launch screen art from code.
//
//   flutter test tool/export_icons_test.dart
//
// - ios/Runner/Assets.xcassets/AppIcon.appiconset/: every size in its
//   Contents.json, as opaque RGB PNGs (no alpha channel, as the App Store
//   requires).
// - ios/Runner/Assets.xcassets/LaunchImage.imageset/: the Axo on transparent,
//   160pt at 1x, 2x and 3x, over the storyboard's background colour.
// - android/app/src/main/res/: the legacy mipmap icons, the adaptive icon's
//   foreground, and the launch Axo (drawable-*dpi/splash_axo.png) for the
//   launch background and the Android 12 splash screen.
//
// The icon is the Axo framed on its head over a calm ocean gradient. If the
// colours below change, also change the matching ones in
// ios/Runner/Base.lproj/LaunchScreen.storyboard and in
// android/app/src/main/res/values/ic_launcher_colors.xml.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/axo/axo_geometry.dart';
import 'package:wellnessmate/core/axo/axo_morph.dart';
import 'package:wellnessmate/core/axo/axo_outfit.dart';
import 'package:wellnessmate/core/axo/axo_painter.dart';
import 'package:wellnessmate/core/theme/wm_palette.dart';

const iconTop = ui.Color(0xFFCAE1FF); // WmPalette.ocean.light
const iconBottom = ui.Color(0xFF8FC4FF); // between ocean.soft and ocean.sky
const splashColour = ui.Color(0xFFCAE1FF);

const res = 'android/app/src/main/res';
const appIcons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
const launchImages = 'ios/Runner/Assets.xcassets/LaunchImage.imageset';

/// Draws the Axo with the middle of its head at [centre], the gills
/// [gillsWidth] pixels wide.
void drawAxoOnHead(ui.Canvas canvas, ui.Offset centre, double gillsWidth) {
  final s = gillsWidth / (326.1 - 18.8);
  final head = AxoGeometry.headCentre - const ui.Offset(AxoGeometry.left, AxoGeometry.top);
  canvas.save();
  canvas.translate(centre.dx - head.dx * s, centre.dy - head.dy * s);
  paintAxo(
    canvas,
    ui.Size(AxoGeometry.width * s, AxoGeometry.height * s),
    AxoMorph.mist,
    AxoOutfit.none,
    AxoPose.rest,
  );
  canvas.restore();
}

void drawBackground(ui.Canvas canvas, double px) {
  final rect = ui.Offset.zero & ui.Size(px, px);
  canvas.drawRect(
    rect,
    ui.Paint()..shader = ui.Gradient.linear(ui.Offset.zero, ui.Offset(0, px), [iconTop, iconBottom]),
  );
  final fill = ui.Paint()..color = const ui.Color(0x38FFFFFF);
  final edge = ui.Paint()
    ..color = const ui.Color(0x66FFFFFF)
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = px * 0.004;
  for (final (x, y, r) in const [
    (0.17, 0.13, 0.034),
    (0.80, 0.15, 0.048),
    (0.90, 0.07, 0.020),
    (0.10, 0.85, 0.040),
  ]) {
    canvas.drawCircle(ui.Offset(x * px, y * px), r * px, fill);
    canvas.drawCircle(ui.Offset(x * px, y * px), r * px, edge);
  }
}

/// The whole icon: gradient, bubbles, Axo. Gills span 78% of the width.
void drawIcon(ui.Canvas canvas, double px, {double radius = 0}) {
  if (radius > 0) {
    canvas.clipRRect(
      ui.RRect.fromRectAndRadius(ui.Offset.zero & ui.Size(px, px), ui.Radius.circular(radius * px)),
    );
  }
  drawBackground(canvas, px);
  drawAxoOnHead(canvas, ui.Offset(px / 2, px / 2), px * 0.78);
}

/// The Axo alone for the adaptive icon: gills span 62% of the 108dp canvas,
/// so they stay inside the 66% safe zone.
void drawForeground(ui.Canvas canvas, double px) {
  drawAxoOnHead(canvas, ui.Offset(px / 2, px / 2), px * 0.62);
}

/// The launch Axo: [box] pixels square canvas, the Axo 160 units tall in a
/// canvas of [canvasUnits], fading out at the bottom so there is no hard cut
/// on the flat background.
void drawLaunch(ui.Canvas canvas, double box, double canvasUnits) {
  final u = box / canvasUnits;
  final side = 160 * u;
  final origin = ui.Offset((box - side) / 2, (box - side) / 2);
  canvas.saveLayer(ui.Offset.zero & ui.Size(box, box), ui.Paint());
  canvas.translate(origin.dx, origin.dy);
  drawAxoOnHead(canvas, ui.Offset(side / 2, side / 2), side * 0.78);
  canvas.drawRect(
    ui.Offset.zero & ui.Size(side, side),
    ui.Paint()
      ..blendMode = ui.BlendMode.dstIn
      ..shader = ui.Gradient.linear(
        ui.Offset(0, side * 0.62),
        ui.Offset(0, side),
        const [ui.Color(0xFFFFFFFF), ui.Color(0x00FFFFFF)],
      ),
  );
  canvas.restore();
}

Future<ui.Image> render(int px, void Function(ui.Canvas canvas) draw) {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  return recorder.endRecording().toImage(px, px);
}

Future<void> savePng(String path, int px, void Function(ui.Canvas canvas) draw, {bool opaque = false}) async {
  final image = await render(px, draw);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(opaque ? await stripAlpha(image) : bytes);
}

/// Encodes [image] as an 8-bit RGB PNG, with no alpha channel at all.
Future<Uint8List> stripAlpha(ui.Image image) async {
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  final w = image.width, h = image.height;
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0);
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      raw.add([rgba[i], rgba[i + 1], rgba[i + 2]]);
    }
  }
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out.add(_u32(data.length));
    out.add(body);
    out.add(_u32(_crc32(body)));
  }

  chunk('IHDR', [..._u32(w), ..._u32(h), 8, 2, 0, 0, 0]);
  chunk('IDAT', ZLibEncoder(level: 9).convert(raw.toBytes()));
  chunk('IEND', const []);
  return out.toBytes();
}

List<int> _u32(int v) => [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 255] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}

void main() {
  testWidgets('export icons', (tester) async {
    // Keep the palette in the file honest.
    expect(iconTop, WmPalette.ocean.light);

    await tester.runAsync(() async {
      // iOS app icons, one file per entry in Contents.json.
      final contents = File('$appIcons/Contents.json').readAsStringSync();
      final entries = RegExp(
        r'"size":"([\d.]+)x[\d.]+","idiom":"[^"]+","filename":"([^"]+)","scale":"(\d)x"',
      ).allMatches(contents);
      expect(entries, isNotEmpty);
      for (final m in entries) {
        final px = (double.parse(m[1]!) * int.parse(m[3]!)).round();
        await savePng('$appIcons/${m[2]}', px, (c) => drawIcon(c, px.toDouble()), opaque: true);
      }

      // iOS launch image: 160pt square canvas.
      for (final (name, scale) in const [('LaunchImage', 1), ('LaunchImage@2x', 2), ('LaunchImage@3x', 3)]) {
        final px = 160 * scale;
        await savePng('$launchImages/$name.png', px, (c) => drawLaunch(c, px.toDouble(), 160));
      }

      // Android, by density.
      const densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
      for (final e in densities.entries) {
        final legacy = (48 * e.value).round();
        await savePng(
          '$res/mipmap-${e.key}/ic_launcher.png',
          legacy,
          (c) => drawIcon(c, legacy.toDouble(), radius: 0.2),
        );
        final fg = (108 * e.value).round();
        await savePng('$res/mipmap-${e.key}/ic_launcher_foreground.png', fg, (c) => drawForeground(c, fg.toDouble()));
        // 288dp canvas: what the Android 12 splash screen expects.
        final splash = (288 * e.value).round();
        await savePng('$res/drawable-${e.key}/splash_axo.png', splash, (c) => drawLaunch(c, splash.toDouble(), 288));
      }
    });
  });
}
