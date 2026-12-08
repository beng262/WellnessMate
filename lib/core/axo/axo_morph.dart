import 'package:material_ui/material_ui.dart';

/// How a colour is laid on: plain, or with stars, patches, two halves, a
/// fade, or a glow. Spots and freckles are markings, worn like accessories.
enum AxoPattern { plain, stars, patches, chimera, ombre, glow }

/// The colours the axolotl can be, named after real axolotl morphs where
/// there is one. One of the three base colours, grey, pink and green, is
/// chosen at sign-up and is yours; every other colour is in the market.
enum AxoMorph {
  mist('Mist', 'Periwinkle', Color(0xFFA7B5D1), Color(0xFF66748F), Color(0xFF6E82A7), Color(0xFF43424B)),
  // Blossom and Moss are the pink and green from the original design, with
  // coloured eyes and mouths.
  blossom(
    'Blossom',
    'Leucistic pink',
    Color(0xFFFFD6EB),
    Color(0xFFFF6BB7),
    Color(0xFFFFA4D2),
    Color(0xFFD9599C),
    eye: Color(0xFF83BDFF),
    mouth: Color(0xFFFF6DB8),
    tongue: Color(0xFFFF0C88),
  ),
  sunny('Sunny', 'Golden', Color(0xFFFFE19A), Color(0xFFE29F3A), Color(0xFFF0B565), Color(0xFF946420)),
  lilac('Lilac', 'Lavender', Color(0xFFD6CAF5), Color(0xFF9783D6), Color(0xFFB6A4EA), Color(0xFF5B4B95)),
  moss(
    'Moss',
    'Sage green',
    Color(0xFF9FD4C4),
    Color(0xFF668F83),
    Color(0xFF6DBCA4),
    Color(0xFF4F7C6F),
    eye: Color(0xFF423849),
    mouth: Color(0xFF3F6257),
    tongue: Color(0xFF6DBCA4),
  ),
  coral('Coral', 'Peach', Color(0xFFFFD0BE), Color(0xFFF0715A), Color(0xFFF89C86), Color(0xFFB0503B)),
  mint('Mint', 'Seafoam', Color(0xFFC6EEDC), Color(0xFF4FB990), Color(0xFF8ED7B7), Color(0xFF2F7A5C)),
  sky('Sky', 'Glow blue', Color(0xFFC2E4FF), Color(0xFF3E9BEA), Color(0xFF86C3F5), Color(0xFF2A69A8)),
  copper('Copper', 'Copper', Color(0xFFEBB894), Color(0xFFB4643C), Color(0xFFD98E6A), Color(0xFF7A3E22)),
  snow('Snow', 'White albino', Color(0xFFFBF8F6), Color(0xFFE2546C), Color(0xFFFFB2C0), Color(0xFFB9A9AE)),
  midnight('Midnight', 'Melanoid', Color(0xFF555A73), Color(0xFF2D3044), Color(0xFF8A7FB0), Color(0xFF1E2030)),
  galaxy(
    'Galaxy',
    'Starry night',
    Color(0xFF454C9E),
    Color(0xFF9C7CF4),
    Color(0xFF8A7FE0),
    Color(0xFF1E2160),
    pattern: AxoPattern.stars,
    accent: Color(0xFFFFFFFF),
  ),
  lemon('Lemon', 'Sherbet yellow', Color(0xFFFFF4A8), Color(0xFFE5C22B), Color(0xFFF7D96A), Color(0xFFA08514)),
  ocean('Ocean', 'Teal', Color(0xFF9FE0DA), Color(0xFF26A39A), Color(0xFF6CCAC2), Color(0xFF1B6F69)),
  bubblegum(
    'Bubblegum',
    'Pink with blue gills',
    Color(0xFFFFCFE6),
    Color(0xFF5FA8FF),
    Color(0xFFFF9CC9),
    Color(0xFFB36A8E),
  ),
  cocoa('Cocoa', 'Chocolate', Color(0xFFB08467), Color(0xFF6E4632), Color(0xFFD69C7E), Color(0xFF4E2F20)),
  sunset(
    'Sunset',
    'Peach to pink fade',
    Color(0xFFFFD9A8),
    Color(0xFFF2708F),
    Color(0xFFFF9FA8),
    Color(0xFFB04E6A),
    pattern: AxoPattern.ombre,
    accent: Color(0xFFFFA9C6),
  ),
  piebald(
    'Piebald',
    'White with patches',
    Color(0xFFFBF8F6),
    Color(0xFFF08FA8),
    Color(0xFFFFB9C8),
    Color(0xFFADA3A8),
    pattern: AxoPattern.patches,
    accent: Color(0xFF5E5A6B),
  ),
  chimera(
    'Chimera',
    'Half Mist, half Blossom',
    Color(0xFFA7B5D1),
    Color(0xFF66748F),
    Color(0xFF6E82A7),
    Color(0xFF43424B),
    pattern: AxoPattern.chimera,
    partner: AxoMorph.blossom,
  ),
  firefly(
    'Firefly',
    'Glows in the dark',
    Color(0xFFD9FFA8),
    Color(0xFF7FD35A),
    Color(0xFFB4F07F),
    Color(0xFF4F8C3A),
    pattern: AxoPattern.glow,
    accent: Color(0xFFC8FF7A),
  ),
  rose('Rose', 'Dusty rose', Color(0xFFEDC0C7), Color(0xFFC0607A), Color(0xFFE38FA1), Color(0xFF8E4A5B)),
  berry('Berry', 'Raspberry', Color(0xFFF5B3CD), Color(0xFFC2185B), Color(0xFFEA739F), Color(0xFF8A1846)),
  cherry('Cherry', 'Red', Color(0xFFFFBDB8), Color(0xFFE0393E), Color(0xFFFF7E7E), Color(0xFFA0262A)),
  tangerine('Tangerine', 'Orange', Color(0xFFFFCB95), Color(0xFFF27B1F), Color(0xFFFFA160), Color(0xFFB0560F)),
  sand('Sand', 'Beach beige', Color(0xFFF2E2C6), Color(0xFFC9A06A), Color(0xFFF0B9A0), Color(0xFF8E7148)),
  lime('Lime', 'Zesty green', Color(0xFFD9F5A6), Color(0xFF7CB82F), Color(0xFFADDC66), Color(0xFF557F1D)),
  fern('Fern', 'Deep green', Color(0xFF8DB596), Color(0xFF3F6B4C), Color(0xFFA6D0AF), Color(0xFF2C4A35)),
  ice('Ice', 'Frosty blue', Color(0xFFE8F7FF), Color(0xFF7CC6F0), Color(0xFFFFC7DE), Color(0xFF8AA9BF)),
  denim('Denim', 'Indigo blue', Color(0xFF9DAEE0), Color(0xFF3A4FA3), Color(0xFFB8C3EE), Color(0xFF2A3878)),
  plum('Plum', 'Deep purple', Color(0xFFB399CB), Color(0xFF5E3A82), Color(0xFFCDAEE3), Color(0xFF432A5E)),
  storm('Storm', 'Slate grey', Color(0xFFC2C7CF), Color(0xFF6C7280), Color(0xFFD6AFBB), Color(0xFF4A505C)),
  peacock(
    'Peacock',
    'Green to blue fade',
    Color(0xFF98E6C9),
    Color(0xFF2F7FD0),
    Color(0xFF74D0C2),
    Color(0xFF246A7A),
    pattern: AxoPattern.ombre,
    accent: Color(0xFF86B6F2),
  ),
  cottonCandy(
    'Cotton candy',
    'Pink to blue fade',
    Color(0xFFFFD3E8),
    Color(0xFF9C8CF0),
    Color(0xFFFF9FCB),
    Color(0xFF8A6FA8),
    pattern: AxoPattern.ombre,
    accent: Color(0xFFC2E3FF),
  ),
  lava(
    'Lava',
    'Orange to red fade',
    Color(0xFFFFC985),
    Color(0xFFE0393E),
    Color(0xFFFF9070),
    Color(0xFFA0362A),
    pattern: AxoPattern.ombre,
    accent: Color(0xFFFF7262),
  ),
  calico(
    'Calico',
    'White with orange patches',
    Color(0xFFFBF8F6),
    Color(0xFFE07A3A),
    Color(0xFFFFB9A0),
    Color(0xFFADA3A8),
    pattern: AxoPattern.patches,
    accent: Color(0xFFF0A050),
  ),
  dalmatian(
    'Dalmatian',
    'White with dark patches',
    Color(0xFFFBF8F6),
    Color(0xFF5E5A6B),
    Color(0xFFFFB9C8),
    Color(0xFFADA3A8),
    pattern: AxoPattern.patches,
    accent: Color(0xFF2E2B36),
  ),
  nebula(
    'Nebula',
    'Pink starry night',
    Color(0xFF7D52A1),
    Color(0xFFFF8BD1),
    Color(0xFFC77EE3),
    Color(0xFF3E2160),
    pattern: AxoPattern.stars,
    accent: Color(0xFFFFFFFF),
  ),
  moonbeam(
    'Moonbeam',
    'Glows pale blue',
    Color(0xFFDFE9FF),
    Color(0xFF8FA8F5),
    Color(0xFFFFC6E0),
    Color(0xFF6C7FB8),
    pattern: AxoPattern.glow,
    accent: Color(0xFFBFD4FF),
  ),
  aurora(
    'Aurora',
    'Glows pink',
    Color(0xFFFFD9F1),
    Color(0xFFE86CC4),
    Color(0xFFFFA8D8),
    Color(0xFFA84C8C),
    pattern: AxoPattern.glow,
    accent: Color(0xFFFF9BE0),
  ),
  harlequin(
    'Harlequin',
    'Half Sky, half Sunny',
    Color(0xFFC2E4FF),
    Color(0xFF3E9BEA),
    Color(0xFF86C3F5),
    Color(0xFF2A69A8),
    pattern: AxoPattern.chimera,
    partner: AxoMorph.sunny,
  );

  const AxoMorph(
    this.label,
    this.description,
    this.body,
    this.gill,
    this.cheek,
    this.shade, {
    this.pattern = AxoPattern.plain,
    this.accent = const Color(0x00000000),
    this.partner,
    this.eye,
    this.mouth,
    this.tongue,
  });

  final String label;
  final String description;
  final Color body;
  final Color gill;
  final Color cheek;
  final Color shade;
  final AxoPattern pattern;

  /// Spots, stars, patches, the far end of a fade, or the glow.
  final Color accent;

  /// For a chimera, the colour of the axolotl's right half.
  final AxoMorph? partner;

  /// Eye, mouth and tongue colours; when null the eyes and mouth are near
  /// black and the tongue matches the cheeks.
  final Color? eye;
  final Color? mouth;
  final Color? tongue;

  /// One of the three colours offered at sign-up. The one chosen is yours;
  /// the others are in the market like every other colour.
  bool get starter => starters.contains(this);

  static const starters = [mist, blossom, moss];

  /// Patterned colours: stars, patches, halves, fades and glows.
  bool get fancy => pattern != AxoPattern.plain;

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
}
