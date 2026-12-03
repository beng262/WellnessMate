import 'package:material_ui/material_ui.dart';

import 'wm_palette.dart';

/// Nunito for text and Fredoka for headings, white rounded shapes on blue,
/// as in the original design. Each colour theme recolours the same shades.
abstract final class AppTheme {
  static const font = 'Nunito';
  static const headingFont = 'Fredoka';

  /// Fredoka has no ğ, ş or İ; Nunito fills in so Turkish still matches.
  static const headingFallback = [font];

  static ThemeData build([AppColorTheme colorTheme = AppColorTheme.oceanBlue]) {
    final wm = WmPalette.of(colorTheme);
    final scheme = ColorScheme.fromSeed(seedColor: wm.base, brightness: Brightness.light).copyWith(
      primary: wm.deep,
      onPrimary: Colors.white,
      secondary: wm.base,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: wm.deep,
      onSurfaceVariant: wm.text,
      outline: wm.mist,
      outlineVariant: wm.track,
      error: const Color(0xFFE0476B),
    );
    final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: font,
      scaffoldBackgroundColor: wm.base,
      extensions: [wm],
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(bodyColor: wm.deep, displayColor: wm.deep)
          .copyWith(
            bodyLarge: base.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            bodyMedium: base.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            titleLarge: _heading(base.textTheme.titleLarge, wm.deep),
            titleMedium: _heading(base.textTheme.titleMedium, wm.deep),
            headlineSmall: _heading(base.textTheme.headlineSmall, wm.deep),
            headlineMedium: _heading(base.textTheme.headlineMedium, wm.deep),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: wm.base,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: const TextStyle(
          fontFamily: headingFont,
          fontFamilyFallback: headingFallback,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.white,
        contentTextStyle: TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700, color: wm.deep),
        actionTextColor: wm.deep,
        shape: round,
        elevation: 4,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: round,
        titleTextStyle: TextStyle(
          fontFamily: headingFont,
          fontFamilyFallback: headingFallback,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: wm.deep,
        ),
        contentTextStyle: TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600, color: wm.text),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: round,
        textStyle: TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700, color: wm.deep),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: wm.mist),
        border: InputBorder.none,
        counterStyle: TextStyle(color: wm.pale, fontSize: 11),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: wm.deep,
          textStyle: const TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: wm.light,
          foregroundColor: wm.base,
          shape: round,
          textStyle: const TextStyle(
            fontFamily: headingFont,
            fontFamilyFallback: headingFallback,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: wm.base,
        selectionColor: wm.light,
        selectionHandleColor: wm.base,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: wm.base),
    );
  }

  static TextStyle? _heading(TextStyle? style, Color color) => style?.copyWith(
    fontFamily: headingFont,
    fontFamilyFallback: headingFallback,
    fontWeight: FontWeight.w600,
    color: color,
  );
}
