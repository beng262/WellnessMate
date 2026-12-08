/// Growing up, by days shown up, all time: seven levels, from a hatchling
/// to a grown-up. Days are never lost, so an axolotl never shrinks back,
/// and once it's grown there's nothing more to chase.
enum AxoStage {
  hatchling('Hatchling', 0, 'Just out of the egg, all sleepy smiles.'),
  baby('Baby', 2, 'Eyes open, and curious about everything.'),
  little('Little one', 5, 'A bit taller, and a lot braver.'),
  youngster('Youngster', 9, 'Stretching out, with longer legs to paddle.'),
  teen('Teen', 14, 'Old enough to go and visit friends.'),
  young('Young adult', 25, 'Nearly full size, and very sure of itself.'),
  grown('Grown-up', 40, 'As big as an axolotl gets. You did that together.');

  const AxoStage(this.label, this.from, this.about);

  final String label;

  /// Days shown up when this stage starts.
  final int from;

  /// One line about an axolotl this age.
  final String about;

  /// Days shown up to be fully grown.
  static const grownAt = 40;

  /// How small a hatchling is drawn, where 1 is grown (see `paintAxo`).
  static const _newborn = 0.1;

  static AxoStage of(int shownUp) => values.lastWhere((s) => shownUp >= s.from);

  /// How grown an axolotl is drawn after [shownUp] days: it grows a little
  /// with every one, from 0.1 when you first meet to 1 at [grownAt].
  static double growthAt(int shownUp) => _newborn + (1 - _newborn) * (shownUp / grownAt).clamp(0.0, 1.0);

  /// The stage an axolotl drawn at [growth] is in.
  static AxoStage ofGrowth(double growth) => values.lastWhere((s) => growth >= s.growth - 1e-9);

  /// 1 for a hatchling, up to 7.
  int get level => index + 1;

  /// How grown it's drawn on the first day of this stage.
  double get growth => growthAt(from);

  /// The stage after this one, or null once grown.
  AxoStage? get next => this == grown ? null : values[index + 1];

  /// Old enough to go visiting.
  bool get canVisit => index >= teen.index;

  /// "a Teen", "a Hatchling".
  String get aLabel => 'a $label';
}
