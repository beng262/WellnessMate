# Furniture sprites

Every piece of furniture in the room is a PNG in `assets/furniture/`. Redraw
any of them and the app uses your version; the market's tiles do too.

## Redrawing one

1. Open the PNG (or the matching one in `design/figma/furniture/`) in Figma.
2. Keep the **frame size** exactly as it is. The frame is the piece's spot in
   the room, drawn at 4 pixels per room unit; the bottom of the frame is a
   little below where the piece touches the floor.
3. Draw on a transparent background and export **PNG at 1x** with the same
   file name, then replace the file in `assets/furniture/`.
4. Run the check, which says if a sprite changed shape or got too small:

   ```
   flutter test test/features/sprites_test.dart
   ```

If you do want a different shape, change the piece's `box` in
`lib/features/room/furniture.dart` to match (box size × 4 = pixel size).

## Pieces that follow the theme

The egg chair, pebble, clock and striped rug are drawn in Ocean Blue and white,
and the app turns their blues to each theme's colour. Keep them to blues,
greys and white; other colours would be turned too.

## Moving parts

These are drawn by the app on top of the sprite, so leave them out:

- the clock's hands (they show the real time)
- the sparkles around the treasure chest
- the axolotl inside the portrait frame (it's your own axolotl)

The seaweed sways as a whole from its base.

## Making them again from code

`flutter test tool/export_art_test.dart` makes any sprite that's missing and
never overwrites one that's there. To remake all of them from the drawn
versions, run it with `OVERWRITE_SPRITES=1`.

It also refreshes `design/figma/`: every axolotl colour, every accessory on the
axolotl, every piece of furniture and the starter room, ready to drop into
Figma.
