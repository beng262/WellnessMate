import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';

/// Turns SVG path data (the `d` attribute) into a [Path].
Path svgPath(String data) {
  final path = Path();
  writeSvgPathDataToPath(data, _PathWriter(path));
  return path;
}

/// An ellipse drawn in its own box at (0, 0) and placed with an SVG
/// `matrix(a b c d e f)`, the way design tools export rotated ellipses.
Path svgEllipse(double rx, double ry, List<double> m) {
  return (Path()..addOval(Rect.fromLTWH(0, 0, rx * 2, ry * 2))).transform(
    Float64List.fromList([m[0], m[1], 0, 0, m[2], m[3], 0, 0, 0, 0, 1, 0, m[4], m[5], 0, 1]),
  );
}

/// An ellipse at ([cx], [cy]) turned by [degrees] about its centre.
Path rotatedEllipse(double cx, double cy, double rx, double ry, double degrees) {
  final a = degrees * math.pi / 180;
  final c = math.cos(a), s = math.sin(a);
  final oval = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2));
  return oval.transform(Float64List.fromList([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, cx, cy, 0, 1]));
}

Path circlePath(double cx, double cy, double r) => Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));

class _PathWriter extends PathProxy {
  _PathWriter(this.path);

  final Path path;

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
