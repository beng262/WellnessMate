import 'package:material_ui/material_ui.dart';

/// Brand colours, taken from the axolotl design (Base Axo.svg).
///
/// This is the one place to change the palette: the theme and every screen
/// read from here.
abstract final class AppColors {
  // Light: a sunny pond.
  static const pond = Color(0xFFA5FFF7); // the water behind the axolotl
  static const pondDeep = Color(0xFF7FE6DC); // the pond floor
  static const axoBody = Color(0xFFA7B5D1);
  static const gill = Color(0xFF66748F); // gills and tail; the primary colour
  static const cheek = Color(0xFF6E82A7);
  static const ink = Color(0xFF2B3450); // deep water; body text
  static const mist = Color(0xFFF4FBFF); // page background
  static const line = Color(0xFFE3EAF4); // hairlines and empty tracks
  static const reward = Color(0xFFFFE3D6); // streaks and unlocks
  static const onReward = Color(0xFF8A3A1E);
  static const rewardStrong = Color(0xFFE8896A);
  static const danger = Color(0xFFC2413A);

  // Dark: the pond at night.
  static const nightPond = Color(0xFF1F4F55);
  static const nightPondDeep = Color(0xFF173C41);
  static const nightBackground = Color(0xFF131A2A);
  static const nightSurface = Color(0xFF1D2538);
  static const nightLine = Color(0xFF2C364D);
  static const nightInk = Color(0xFFE8EEF8);
  static const nightReward = Color(0xFF4A2A20);
  static const onNightReward = Color(0xFFFFCDB8);
  static const nightDanger = Color(0xFFFF8A80);
}

/// Colours that aren't part of Material's [ColorScheme], resolved per
/// brightness. Read with `Theme.of(context).extension<PondColors>()!` or the
/// `context.pond` shortcut.
@immutable
class PondColors extends ThemeExtension<PondColors> {
  const PondColors({
    required this.water,
    required this.waterDeep,
    required this.reward,
    required this.onReward,
    required this.rewardStrong,
    required this.line,
  });

  final Color water;
  final Color waterDeep;
  final Color reward;
  final Color onReward;
  final Color rewardStrong;
  final Color line;

  static const light = PondColors(
    water: AppColors.pond,
    waterDeep: AppColors.pondDeep,
    reward: AppColors.reward,
    onReward: AppColors.onReward,
    rewardStrong: AppColors.rewardStrong,
    line: AppColors.line,
  );

  static const dark = PondColors(
    water: AppColors.nightPond,
    waterDeep: AppColors.nightPondDeep,
    reward: AppColors.nightReward,
    onReward: AppColors.onNightReward,
    rewardStrong: AppColors.rewardStrong,
    line: AppColors.nightLine,
  );

  @override
  PondColors copyWith({
    Color? water,
    Color? waterDeep,
    Color? reward,
    Color? onReward,
    Color? rewardStrong,
    Color? line,
  }) {
    return PondColors(
      water: water ?? this.water,
      waterDeep: waterDeep ?? this.waterDeep,
      reward: reward ?? this.reward,
      onReward: onReward ?? this.onReward,
      rewardStrong: rewardStrong ?? this.rewardStrong,
      line: line ?? this.line,
    );
  }

  @override
  PondColors lerp(PondColors? other, double t) {
    if (other == null) return this;
    return PondColors(
      water: Color.lerp(water, other.water, t)!,
      waterDeep: Color.lerp(waterDeep, other.waterDeep, t)!,
      reward: Color.lerp(reward, other.reward, t)!,
      onReward: Color.lerp(onReward, other.onReward, t)!,
      rewardStrong: Color.lerp(rewardStrong, other.rewardStrong, t)!,
      line: Color.lerp(line, other.line, t)!,
    );
  }
}

extension PondColorsContext on BuildContext {
  PondColors get pond => Theme.of(this).extension<PondColors>()!;
}
