import 'package:material_ui/material_ui.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/living_axo.dart';
import '../../core/theme/look_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';
import 'furniture.dart';
import 'jelly_buddy.dart';
import 'room_view.dart';

/// The whole room with the axolotl and the jellyfish in it, fitted into
/// whatever box it's given. For the shop and the Theme page.
class RoomScene extends StatelessWidget {
  const RoomScene({
    super.key,
    required this.setup,
    required this.morph,
    this.outfit = AxoOutfit.none,
    this.look,
    this.axoKey,
    this.guest,
  });

  final RoomSetup setup;
  final AxoMorph morph;
  final AxoOutfit outfit;
  final LookSettings? look;
  final GlobalKey<LivingAxoState>? axoKey;

  /// A visiting axolotl, standing to the right with its name over it.
  final Guest? guest;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = RoomLayout.framed(constraints.biggest);
          final axoHeight = 130 * layout.scale;
          final feet = layout.axoFeet;
          final buddy = layout.at(230.6, 266);
          return Stack(
            children: [
              Positioned.fill(
                child: RoomView(setup: setup, morph: morph, outfit: outfit, look: look, framed: true),
              ),
              Positioned(
                left: buddy.dx,
                top: buddy.dy,
                child: JellyBuddy(scale: layout.scale),
              ),
              Positioned(
                left: feet.dx - LivingAxo.headX(axoHeight),
                top: feet.dy - 0.9795 * axoHeight,
                child: LivingAxo(
                  key: axoKey,
                  morph: morph,
                  outfit: outfit,
                  height: axoHeight,
                  shadow: RoomColors(context.wm, setup).shadow,
                ),
              ),
              if (guest != null) GuestAxo.placed(guest!, layout, shadow: RoomColors(context.wm, setup).shadow),
            ],
          );
        },
      ),
    );
  }
}

/// An axolotl visiting from a friend's room.
class Guest {
  const Guest({required this.morph, required this.outfit, required this.name, this.growth = 1});

  final AxoMorph morph;
  final AxoOutfit outfit;

  /// Shown over it, like "Mina's Bubbles".
  final String name;
  final double growth;
}

/// A visiting axolotl, a little to the right of the room's own, with its
/// name on a tag over its head.
class GuestAxo extends StatelessWidget {
  const GuestAxo({super.key, required this.guest, required this.height, this.shadow, this.onTap});

  final Guest guest;
  final double height;
  final Color? shadow;
  final VoidCallback? onTap;

  /// Where a guest stands in a room laid out by [layout].
  static Widget placed(Guest guest, RoomLayout layout, {Color? shadow, VoidCallback? onTap, Key? key}) {
    final height = 110 * layout.scale;
    final feet = layout.at(292, 306);
    return Positioned(
      key: key,
      left: feet.dx - LivingAxo.headX(height) - 40,
      top: feet.dy - 0.9795 * height - 26,
      child: GuestAxo(guest: guest, height: height, shadow: shadow, onTap: onTap),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return SizedBox(
      width: LivingAxo.headX(height) * 2 + 80,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(guest.name, maxLines: 1, style: wmText(12, wm.deep, bold: true)),
            ),
          ),
          const SizedBox(height: 4),
          LivingAxo(
            morph: guest.morph,
            outfit: guest.outfit,
            height: height,
            growth: guest.growth,
            shadow: shadow,
            semanticLabel: '${guest.name}, visiting',
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}
