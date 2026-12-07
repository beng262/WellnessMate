import 'package:material_ui/material_ui.dart';

import 'svg_path.dart';

/// The icons from the home screen prototype, drawn as vectors so they stay
/// sharp at any size and take any colour.
enum WmIcon {
  calendar(
    Rect.fromLTRB(44, 720.4, 75, 754.6),
    [
      IconLayer(
        'M51.6071 730.84H67.2695M50.5383 721.961V724.625M68.1328 721.961V724.625M73.3125 729.5L73.3125 748.164C73.3125 750.856 71.1299 753.039 68.4375 753.039H50.5625C47.8701 753.039 45.6875 750.856 45.6875 748.164V729.5C45.6875 726.807 47.8701 724.625 50.5625 724.625H68.4375C71.1299 724.625 73.3125 726.807 73.3125 729.5Z',
        stroke: 3,
      ),
    ],
  ),
  dashboard(
    Rect.fromLTRB(283.3, 721.3, 316.7, 754.7),
    [
      IconLayer(
        'M294.963 748.549L298.999 752.586C299.552 753.138 300.448 753.138 301.001 752.586L305.037 748.549C305.59 747.996 305.59 747.1 305.037 746.548L301.001 742.511C300.448 741.959 299.552 741.959 298.999 742.511L294.963 746.548C294.41 747.1 294.41 747.996 294.963 748.549ZM285.414 739.001L289.451 743.037C290.004 743.59 290.9 743.59 291.452 743.037L295.489 739.001C296.041 738.448 296.041 737.552 295.489 736.999L291.452 732.963C290.9 732.41 290.004 732.41 289.451 732.963L285.414 736.999C284.862 737.552 284.862 738.448 285.414 739.001ZM304.511 739.001L308.548 743.037C309.1 743.59 309.996 743.59 310.549 743.037L314.586 739.001C315.138 738.448 315.138 737.552 314.586 736.999L310.549 732.963C309.996 732.41 309.1 732.41 308.548 732.963L304.511 736.999C303.959 737.552 303.959 738.448 304.511 739.001ZM294.963 729.452L298.999 733.489C299.552 734.041 300.448 734.041 301.001 733.489L305.037 729.452C305.59 728.9 305.59 728.004 305.037 727.451L301.001 723.414C300.448 722.862 299.552 722.862 298.999 723.414L294.963 727.451C294.41 728.004 294.41 728.9 294.963 729.452Z',
        stroke: 3,
      ),
    ],
  ),
  plus(Rect.fromLTRB(169.5, 727.5, 190.5, 748.5), [IconLayer('M180 729L180 747M189 738L171 738', stroke: 3)]),
  sparkle(
    Rect.fromLTRB(269.2, 421.2, 286.8, 438.8),
    [
      IconLayer(
        'M280.353 422L281.878 426.122L286 427.647L281.878 429.172L280.353 433.294L278.828 429.172L274.706 427.647L278.828 426.122L280.353 422Z',
        stroke: 1.4,
        fill: true,
      ),
      IconLayer(
        'M273.294 431.412L274.627 433.374L276.588 434.706L274.627 436.038L273.294 438L271.962 436.038L270 434.706L271.962 433.374L273.294 431.412Z',
        stroke: 1.4,
        fill: true,
      ),
    ],
  ),
  drop(
    Rect.fromLTRB(331.4, 50.2, 343.9, 66.5),
    [
      IconLayer(
        'M343.268 60.3127C343.268 63.4243 340.746 65.9469 337.634 65.9469C334.523 65.9469 332 63.4243 332 60.3127C332 57.201 334.523 54.6785 337.634 54.6785C340.746 54.6785 343.268 57.201 343.268 60.3127Z',
        fill: true,
      ),
      IconLayer(
        'M337.276 51.0067C337.455 50.6262 337.948 50.6408 338.26 50.9224C338.26 50.9224 340.295 53.1135 340.921 54.0525C341.547 54.9915 342.622 57.19 343.095 58.9217L343.025 58.6375C343.624 60.8287 342.394 60.4532 341.451 60.1651L333.693 57.7958C333.241 57.6579 333.1 57.09 333.431 56.7567C333.435 56.7524 333.435 56.7451 333.43 56.7415C333.379 56.7059 333.373 56.634 333.416 56.5903C333.993 56.0067 335.16 54.6331 335.756 53.7395C336.382 52.8005 337.097 51.3871 337.276 51.0067Z',
        fill: true,
      ),
      IconLayer(
        'M341.731 62.462C341.41 63.1571 340.289 63.876 339.931 63.7105C339.573 63.545 339.993 62.6472 340.315 61.9521C340.636 61.257 341.107 59.6047 341.557 59.8133C342.008 60.0219 342.053 61.7669 341.731 62.462Z',
        fill: true,
        white: 0.5,
      ),
    ],
  ),
  grow(
    Rect.fromLTRB(277.2, 363.2, 288.8, 374.8),
    [
      IconLayer(
        'M278.357 371.143L280.63 369L282.062 370.339L285.213 367.393M283.069 367.125H285.5V369.398M279.25 374C278.56 374 278 373.44 278 372.75V365.25C278 364.56 278.56 364 279.25 364H286.75C287.44 364 288 364.56 288 365.25V372.75C288 373.44 287.44 374 286.75 374H279.25Z',
        stroke: 1,
      ),
    ],
  ),
  tick(Rect.fromLTRB(293.2, 424.4, 306.8, 435.6), [IconLayer('M304.8 426.4L297.64 433.6L295.2 431.146', stroke: 2)]),
  burger(
    Rect.fromLTRB(10, 50, 40, 75),
    [IconLayer('M12.5 52.5H37.5M12.5 62.5H37.5M12.5 72.5H37.5', stroke: 5)],
  ),
  dots(Rect.fromLTRB(36.5, 422.5, 41.5, 437.5), [IconLayer('M39 425V425.01M39 430V430.01M39 435V435.01', stroke: 2.6)]),
  care(
    Rect.fromLTRB(0, 0, 24, 24),
    [
      IconLayer(
        'M12 20.3C12 20.3 3.4 15.3 3.4 9.2C3.4 6.5 5.5 4.4 8.1 4.4C9.8 4.4 11.2 5.3 12 6.6C12.8 5.3 14.2 4.4 15.9 4.4C18.5 4.4 20.6 6.5 20.6 9.2C20.6 15.3 12 20.3 12 20.3Z',
        stroke: 2,
      ),
    ],
  ),
  // A little shop: a scalloped awning over a counter with a door.
  shop(
    Rect.fromLTRB(0, 0, 24, 24),
    [
      IconLayer(
        'M4.6 3.5H19.4L21 8C21 9.66 19.66 11 18 11C16.34 11 15 9.66 15 8C15 9.66 13.66 11 12 11C10.34 11 9 9.66 9 8C9 9.66 7.66 11 6 11C4.34 11 3 9.66 3 8L4.6 3.5Z',
        stroke: 2,
      ),
      IconLayer('M9 8L9.7 3.5M15 8L14.3 3.5', stroke: 1.6),
      IconLayer('M5 11.4V20.5C5 21.33 5.67 22 6.5 22H17.5C18.33 22 19 21.33 19 20.5V11.4', stroke: 2),
      IconLayer('M9.8 22V17.2C9.8 16.1 10.7 15.2 11.8 15.2H12.2C13.3 15.2 14.2 16.1 14.2 17.2V22', stroke: 2),
    ],
  );

  const WmIcon(this.box, this.layers);

  final Rect box;
  final List<IconLayer> layers;
}

class IconLayer {
  const IconLayer(this.data, {this.stroke, this.fill = false, this.white});

  final String data;
  final double? stroke;
  final bool fill;

  /// Drawn in white at this opacity instead of the icon colour (highlights).
  final double? white;
}

/// One of [WmIcon], [size] points tall (width follows its shape).
class VectorIcon extends StatelessWidget {
  const VectorIcon(this.icon, {super.key, required this.size, required this.color});

  final WmIcon icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final box = icon.box;
    return CustomPaint(size: Size(size * box.width / box.height, size), painter: _IconPainter(icon, color));
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color);

  final WmIcon icon;
  final Color color;

  static final _paths = <WmIcon, List<Path>>{};

  @override
  void paint(Canvas canvas, Size size) {
    final paths = _paths.putIfAbsent(icon, () => [for (final l in icon.layers) svgPath(l.data)]);
    final box = icon.box;
    canvas.scale(size.height / box.height);
    canvas.translate(-box.left, -box.top);
    for (final (i, layer) in icon.layers.indexed) {
      final c = layer.white == null ? color : Colors.white.withValues(alpha: layer.white!);
      if (layer.fill) canvas.drawPath(paths[i], Paint()..color = c);
      if (layer.stroke != null) {
        canvas.drawPath(
          paths[i],
          Paint()
            ..color = c
            ..style = PaintingStyle.stroke
            ..strokeWidth = layer.stroke!
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color;
}
