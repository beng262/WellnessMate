import 'package:material_ui/material_ui.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';
import '../../core/widgets/wm_icons.dart';
import 'furniture.dart';
import 'room_view.dart';

// The controls for arranging the room on the home screen: a pill along the
// top to put everything back or finish, and a bar for the piece picked up,
// with its colours and a way to put it away.

/// Reset and Done, while arranging.
class ArrangePill extends StatelessWidget {
  const ArrangePill({super.key, required this.onReset, required this.onDone});

  final VoidCallback onReset;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 5, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton.icon(
            onPressed: onReset,
            icon: Icon(Icons.restart_alt_rounded, size: 18, color: wm.deep),
            label: Text('Reset', style: wmText(15, wm.deep, bold: true)),
          ),
          const SizedBox(width: 4),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: onDone,
              style: FilledButton.styleFrom(
                backgroundColor: wm.deep,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                textStyle: wmText(15, Colors.white, bold: true),
              ),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The piece picked up: its colours, and Put away. Colours other than its
/// own are bought once for that kind of piece; one not bought yet is tried
/// on first, with a button to buy them.
class PieceBar extends StatelessWidget {
  const PieceBar({
    super.key,
    required this.piece,
    required this.morph,
    required this.unlocked,
    required this.trying,
    required this.price,
    required this.drops,
    required this.onColour,
    required this.onUnlock,
    required this.onPutAway,
  });

  final Placed piece;
  final AxoMorph morph;

  /// Its colours are bought.
  final bool unlocked;

  /// A colour being tried before it's bought.
  final int? trying;
  final int price;
  final int drops;
  final ValueChanged<int> onColour;
  final VoidCallback onUnlock;
  final VoidCallback onPutAway;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final f = piece.furniture;
    final shown = trying ?? piece.colour;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.2), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  f.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: wmText(18, wm.ink, bold: true),
                ),
              ),
              TextButton.icon(
                onPressed: onPutAway,
                icon: Icon(Icons.inventory_2_rounded, size: 17, color: wm.deep),
                label: Text('Put away', style: wmText(14, wm.deep, bold: true)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var n = 0; n < pieceColours; n++)
                _ColourChoice(
                  furniture: f,
                  morph: morph,
                  colour: n,
                  selected: n == shown,
                  locked: !unlocked && n != 0,
                  onTap: () => onColour(n),
                ),
            ],
          ),
          if (trying != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: FilledButton(
                onPressed: onUnlock,
                style: FilledButton.styleFrom(
                  backgroundColor: wm.deep,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  textStyle: wmText(15, Colors.white, bold: true),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(drops < price ? 'Get drops for every colour' : 'Every colour for $price'),
                      const SizedBox(width: 5),
                      const VectorIcon(WmIcon.drop, size: 15, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ColourChoice extends StatelessWidget {
  const _ColourChoice({
    required this.furniture,
    required this.morph,
    required this.colour,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final Furniture furniture;
  final AxoMorph morph;
  final int colour;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final picture = FurniturePicture(furniture: furniture, size: 34, morph: morph);
    return Semantics(
      button: true,
      selected: selected,
      label: colour == 0 ? 'Its own colour' : 'Colour $colour${locked ? ', not bought yet' : ''}',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: wm.foam,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? wm.deep : Colors.transparent, width: 2.5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              colour == 0
                  ? picture
                  : ColorFiltered(
                      colorFilter: ColorFilter.matrix(lookMatrix(hue: pieceHue(colour))),
                      child: picture,
                    ),
              if (locked)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 16,
                    height: 16,
                    padding: const EdgeInsets.all(2.5),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: VectorIcon(WmIcon.drop, size: 11, color: wm.tint(const Color(0xFF2595FF))),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
