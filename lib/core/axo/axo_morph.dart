import 'package:material_ui/material_ui.dart';

/// Spots some colours have.
enum Freckles { none, spots, stars }

/// The colours the axolotl can be, named after real axolotl morphs where
/// there is one. The first five are free to pick at sign-up; the rest are in
/// the shop.
enum AxoMorph {
  mist('Mist', 'Periwinkle', Color(0xFFA7B5D1), Color(0xFF66748F), Color(0xFF6E82A7), Color(0xFF43424B)),
  blossom('Blossom', 'Leucistic pink', Color(0xFFFFE1EA), Color(0xFFE47D9D), Color(0xFFF2A3BB), Color(0xFFB0587A)),
  sunny('Sunny', 'Golden', Color(0xFFFFE19A), Color(0xFFE29F3A), Color(0xFFF0B565), Color(0xFF946420)),
  lilac('Lilac', 'Lavender', Color(0xFFD6CAF5), Color(0xFF9783D6), Color(0xFFB6A4EA), Color(0xFF5B4B95)),
  moss(
    'Moss',
    'Wild type',
    Color(0xFF9AA67A),
    Color(0xFF5F6C45),
    Color(0xFF7D8A5C),
    Color(0xFF39422A),
    freckles: Freckles.spots,
    freckleColor: Color(0xFF6F7B52),
  ),
  coral('Coral', 'Peach', Color(0xFFFFD0BE), Color(0xFFF0715A), Color(0xFFF89C86), Color(0xFFB0503B)),
  mint('Mint', 'Seafoam', Color(0xFFC6EEDC), Color(0xFF4FB990), Color(0xFF8ED7B7), Color(0xFF2F7A5C)),
  sky('Sky', 'Glow blue', Color(0xFFC2E4FF), Color(0xFF3E9BEA), Color(0xFF86C3F5), Color(0xFF2A69A8)),
  copper(
    'Copper',
    'Copper',
    Color(0xFFEBB894),
    Color(0xFFB4643C),
    Color(0xFFD98E6A),
    Color(0xFF7A3E22),
    freckles: Freckles.spots,
    freckleColor: Color(0xFFC07A50),
  ),
  snow('Snow', 'White albino', Color(0xFFFBF8F6), Color(0xFFE2546C), Color(0xFFFFB2C0), Color(0xFFB9A9AE)),
  midnight(
    'Midnight',
    'Melanoid',
    Color(0xFF555A73),
    Color(0xFF2D3044),
    Color(0xFF8A7FB0),
    Color(0xFF1E2030),
    freckles: Freckles.spots,
    freckleColor: Color(0xFF474B62),
  ),
  galaxy(
    'Galaxy',
    'Starry night',
    Color(0xFF454C9E),
    Color(0xFF9C7CF4),
    Color(0xFF8A7FE0),
    Color(0xFF1E2160),
    freckles: Freckles.stars,
    freckleColor: Color(0xFFFFFFFF),
  );

  const AxoMorph(
    this.label,
    this.description,
    this.body,
    this.gill,
    this.cheek,
    this.shade, {
    this.freckles = Freckles.none,
    this.freckleColor = const Color(0x00000000),
  });

  final String label;
  final String description;
  final Color body;
  final Color gill;
  final Color cheek;
  final Color shade;
  final Freckles freckles;
  final Color freckleColor;

  /// Free to pick at sign-up.
  bool get starter => index < 5;

  static List<AxoMorph> get starters => values.where((m) => m.starter).toList();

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
