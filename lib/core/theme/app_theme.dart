import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Belanosima carries the playful voice in headings; body text stays in the
/// platform font so longer journal entries are easy to read.
const _displayFont = 'Belanosima';

abstract final class AppTheme {
  static ThemeData light() => _build(
    brightness: Brightness.light,
    scheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.gill,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.gill,
          onPrimary: Colors.white,
          primaryContainer: AppColors.axoBody,
          onPrimaryContainer: AppColors.ink,
          secondary: AppColors.cheek,
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: AppColors.ink,
          onSurfaceVariant: AppColors.gill,
          outline: AppColors.axoBody,
          outlineVariant: AppColors.line,
          error: AppColors.danger,
        ),
    background: AppColors.mist,
    pond: PondColors.light,
  );

  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    scheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.gill,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.axoBody,
          onPrimary: AppColors.nightBackground,
          primaryContainer: AppColors.gill,
          onPrimaryContainer: AppColors.nightInk,
          secondary: AppColors.cheek,
          onSecondary: AppColors.nightInk,
          surface: AppColors.nightSurface,
          onSurface: AppColors.nightInk,
          onSurfaceVariant: AppColors.axoBody,
          outline: AppColors.gill,
          outlineVariant: AppColors.nightLine,
          error: AppColors.nightDanger,
        ),
    background: AppColors.nightBackground,
    pond: PondColors.dark,
  );

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color background,
    required PondColors pond,
  }) {
    final base = ThemeData(brightness: brightness, useMaterial3: true);
    // ThemeData's text theme carries colours but no sizes until Flutter merges
    // them in at runtime, so start from the size geometry for styles used
    // directly (like the app bar title).
    final text = Typography.material2021().englishLike
        .merge(base.textTheme)
        .apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        );
    TextStyle? display(TextStyle? style) => style?.copyWith(fontFamily: _displayFont, fontWeight: FontWeight.w400);

    final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      extensions: [pond],
      textTheme: text.copyWith(
        displayLarge: display(text.displayLarge),
        displayMedium: display(text.displayMedium),
        displaySmall: display(text.displaySmall),
        headlineLarge: display(text.headlineLarge),
        headlineMedium: display(text.headlineMedium),
        headlineSmall: display(text.headlineSmall),
        titleLarge: display(text.titleLarge),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: display(text.titleLarge),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: rounded,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          side: BorderSide(color: scheme.outline),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outline),
        backgroundColor: scheme.surface,
        // Selected chips sit in the pond colour, so dark text stays readable.
        selectedColor: pond.water,
        labelStyle: TextStyle(color: scheme.onSurface),
        checkmarkColor: scheme.onSurface,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: pond.water,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    );
  }
}
