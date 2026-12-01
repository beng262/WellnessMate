import 'package:material_ui/material_ui.dart';

import 'wm_palette.dart';

/// Belanosima everywhere, white rounded shapes on blue, as in the original
/// design. Each colour theme recolours the same shades.
abstract final class AppTheme {
  static const font = 'Belanosima';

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
      textTheme: base.textTheme.apply(bodyColor: wm.deep, displayColor: wm.deep),
      appBarTheme: AppBarTheme(
        backgroundColor: wm.base,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: const TextStyle(fontFamily: font, fontSize: 22, color: Colors.white),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.white,
        contentTextStyle: TextStyle(fontFamily: font, fontSize: 16, color: wm.deep),
        actionTextColor: wm.deep,
        shape: round,
        elevation: 4,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: round,
        titleTextStyle: TextStyle(fontFamily: font, fontSize: 24, color: wm.deep),
        contentTextStyle: TextStyle(fontFamily: font, fontSize: 16, color: wm.text),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: round,
        textStyle: TextStyle(fontFamily: font, fontSize: 16, color: wm.deep),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: wm.mist),
        border: InputBorder.none,
        counterStyle: TextStyle(color: wm.pale, fontSize: 11),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: wm.deep,
          textStyle: const TextStyle(fontFamily: font, fontSize: 16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: wm.light,
          foregroundColor: wm.base,
          shape: round,
          textStyle: const TextStyle(fontFamily: font, fontSize: 18, fontWeight: FontWeight.bold),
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
}
