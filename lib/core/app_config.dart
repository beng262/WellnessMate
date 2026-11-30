/// Links and settings that change between releases, kept in one place.
abstract final class AppConfig {
  /// Drafts live in `docs/` in this repository. Before launch, move them to a
  /// page you control (for example your GitHub Pages site) and update these.
  static final privacyPolicyUrl = Uri.parse(
    'https://github.com/beng262/WellnessMate/blob/master/docs/privacy-policy.md',
  );
  static final termsUrl = Uri.parse('https://github.com/beng262/WellnessMate/blob/master/docs/terms.md');
}
