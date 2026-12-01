import 'package:material_ui/material_ui.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/living_axo.dart';
import '../../core/theme/look_settings.dart';
import '../../core/theme/wm_palette.dart';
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
  });

  final RoomSetup setup;
  final AxoMorph morph;
  final AxoOutfit outfit;
  final LookSettings? look;
  final GlobalKey<LivingAxoState>? axoKey;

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
                left: feet.dx - axoHeight * LivingAxo.aspectRatio * 0.497,
                top: feet.dy - 0.9795 * axoHeight,
                child: LivingAxo(
                  key: axoKey,
                  morph: morph,
                  outfit: outfit,
                  height: axoHeight,
                  shadow: RoomColors(context.wm).floorShade,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
