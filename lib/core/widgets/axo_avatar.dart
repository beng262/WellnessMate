import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'axo_svg.dart';

/// Colour types the axolotl can take, named after real axolotl morphs.
enum AxoMorph {
  mist('Mist', 'Periwinkle', Color(0xFFA7B5D1), Color(0xFF66748F), Color(0xFF6E82A7), Color(0xFF43424B)),
  blossom('Blossom', 'Leucistic pink', Color(0xFFFFE1EA), Color(0xFFE47D9D), Color(0xFFF2A3BB), Color(0xFFB0587A)),
  sunny('Sunny', 'Golden', Color(0xFFFFE19A), Color(0xFFE29F3A), Color(0xFFF0B565), Color(0xFF946420)),
  lilac('Lilac', 'Lavender', Color(0xFFD6CAF5), Color(0xFF9783D6), Color(0xFFB6A4EA), Color(0xFF5B4B95)),
  moss('Moss', 'Wild type', Color(0xFF9AA67A), Color(0xFF5F6C45), Color(0xFF7D8A5C), Color(0xFF39422A));

  const AxoMorph(this.label, this.description, this.body, this.gill, this.cheek, this.shade);

  final String label;
  final String description;
  final Color body;
  final Color gill;
  final Color cheek;
  final Color shade;

  /// Reads a stored value, including the colours the first version of the
  /// app saved (`blue`, `pink`, `purple`).
  static AxoMorph fromStored(String? value) {
    switch (value) {
      case 'blue':
        return AxoMorph.mist;
      case 'pink':
        return AxoMorph.blossom;
      case 'purple':
        return AxoMorph.lilac;
    }
    for (final morph in values) {
      if (morph.name == value) return morph;
    }
    return AxoMorph.mist;
  }

  String get svg {
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return axoSvgTemplate
        .replaceAll('{body}', hex(body))
        .replaceAll('{gill}', hex(gill))
        .replaceAll('{cheek}', hex(cheek))
        .replaceAll('{shade}', hex(shade));
  }
}

/// The axolotl, drawn at [height] (width follows the drawing's proportions).
class AxoAvatar extends StatelessWidget {
  const AxoAvatar({super.key, this.morph = AxoMorph.mist, this.height = 120, this.semanticLabel});

  final AxoMorph morph;
  final double height;
  final String? semanticLabel;

  static const aspectRatio = 322 / 390;

  static final _cache = <AxoMorph, String>{};

  @override
  Widget build(BuildContext context) {
    final svg = _cache.putIfAbsent(morph, () => morph.svg);
    return SvgPicture.string(
      svg,
      height: height,
      width: height * aspectRatio,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}

/// The axolotl drifting gently up and down, as if floating in water.
/// Holds still when the system asks for reduced motion.
class FloatingAxo extends StatefulWidget {
  const FloatingAxo({super.key, required this.morph, this.height = 140, this.semanticLabel, this.onTap});

  final AxoMorph morph;
  final double height;
  final String? semanticLabel;
  final VoidCallback? onTap;

  @override
  State<FloatingAxo> createState() => FloatingAxoState();
}

class FloatingAxoState extends State<FloatingAxo> with TickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat(reverse: true);
    }
  }

  /// A small happy hop, used when a goal is completed or the axolotl is tapped.
  void hop() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _hop.forward(from: 0);
  }

  @override
  void dispose() {
    _drift.dispose();
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final travel = widget.height * 0.04;
    return GestureDetector(
      onTap: () {
        hop();
        widget.onTap?.call();
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_drift, _hop]),
        builder: (context, child) {
          final drift = Curves.easeInOut.transform(_drift.value) * travel;
          final hop = Curves.easeOut.transform(1 - (2 * _hop.value - 1).abs()) * widget.height * 0.12;
          return Transform.translate(offset: Offset(0, drift - hop), child: child);
        },
        child: AxoAvatar(
          morph: widget.morph,
          height: widget.height,
          semanticLabel: widget.semanticLabel,
        ),
      ),
    );
  }
}
