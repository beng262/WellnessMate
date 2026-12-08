import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/theme/look_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';
import '../profile/profile_repository.dart';
import '../room/furniture.dart';
import '../room/room_scene.dart';

/// Theme: the six colour themes, and gentle adjustments for the room
/// picture, saved as soon as a slider is let go.
class ThemeScreen extends ConsumerStatefulWidget {
  const ThemeScreen({super.key});

  @override
  ConsumerState<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends ConsumerState<ThemeScreen> {
  late LookSettings _draft = ref.read(lookSettingsProvider);

  /// Saves the room adjustments once a slider is let go.
  void _save() => ref.read(lookSettingsProvider.notifier).setBackground(_draft);

  bool get _adjusted =>
      _draft.brightness != 1 || _draft.contrast != 1 || _draft.saturation != 1 || _draft.hue != 0 || _draft.blur != 0;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final current = ref.watch(lookSettingsProvider).theme;
    final profile = ref.watch(profileProvider).value;

    Widget slider({
      required IconData icon,
      required String label,
      required double value,
      required double min,
      required double max,
      required LookSettings Function(double) update,
    }) {
      return Row(
        children: [
          Icon(icon, size: 20, color: wm.text),
          const SizedBox(width: 8),
          SizedBox(width: 82, child: Text(label, style: wmText(14, wm.deep))),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: wm.deep,
                inactiveTrackColor: wm.track,
                thumbColor: Colors.white,
                overlayColor: wm.deep.withValues(alpha: 0.12),
                trackHeight: 6,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 3),
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                semanticFormatterCallback: (v) => label,
                onChanged: (v) => setState(() => _draft = update(v)),
                onChangeEnd: (_) => _save(),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              Row(
                children: [
                  BackArrowButton(onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 8),
                  Text('Theme', style: wmText(24, Colors.white, bold: true)),
                ],
              ),
              const SizedBox(height: 16),
              WhiteBox(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('App colour', style: wmTitle(18, wm.deep)),
                    const SizedBox(height: 2),
                    Text('Colours every page and the room.', style: wmText(13, wm.pale)),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, box) {
                        final width = (box.maxWidth - 16) / 3;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final theme in AppColorTheme.values)
                              SizedBox(
                                width: width,
                                child: _ThemeSwatch(
                                  theme: theme,
                                  selected: theme == current,
                                  onTap: () => ref.read(lookSettingsProvider.notifier).setTheme(theme),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              WhiteBox(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          Expanded(child: Text('Room', style: wmTitle(18, wm.deep))),
                          if (_adjusted)
                            TextButton(
                              onPressed: () {
                                setState(() => _draft = LookSettings(theme: current));
                                _save();
                              },
                              child: Text('Reset', style: wmText(13, wm.deep, bold: true)),
                            ),
                        ],
                      ),
                    ),
                    Text('Make the room softer, brighter or calmer.', style: wmText(13, wm.pale)),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        height: 190,
                        child: RoomScene(
                          setup: profile?.room ?? RoomSetup.starter,
                          morph: profile?.morph ?? AxoMorph.mist,
                          outfit: profile?.outfit ?? AxoOutfit.none,
                          look: _draft.copyWith(theme: current),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    slider(
                      icon: Icons.light_mode_rounded,
                      label: 'Brightness',
                      value: _draft.brightness,
                      min: 0.2,
                      max: 2,
                      update: (v) => _draft.copyWith(brightness: v),
                    ),
                    slider(
                      icon: Icons.contrast_rounded,
                      label: 'Contrast',
                      value: _draft.contrast,
                      min: 0.2,
                      max: 2,
                      update: (v) => _draft.copyWith(contrast: v),
                    ),
                    slider(
                      icon: Icons.water_drop_rounded,
                      label: 'Colour',
                      value: _draft.saturation,
                      min: 0,
                      max: 2,
                      update: (v) => _draft.copyWith(saturation: v),
                    ),
                    slider(
                      icon: Icons.color_lens_rounded,
                      label: 'Tint',
                      value: _draft.hue,
                      min: 0,
                      max: 360,
                      update: (v) => _draft.copyWith(hue: v),
                    ),
                    slider(
                      icon: Icons.blur_on_rounded,
                      label: 'Soft focus',
                      value: _draft.blur,
                      min: 0,
                      max: 10,
                      update: (v) => _draft.copyWith(blur: v),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A theme: its two colours in a circle, ringed when chosen.
class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({required this.theme, required this.selected, required this.onTap});

  final AppColorTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      selected: selected,
      label: '${theme.label} theme',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 58,
                height: 58,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? wm.deep : Colors.transparent, width: 3),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [theme.secondary, theme.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 24) : null,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  theme.label,
                  maxLines: 1,
                  style: wmText(13, selected ? wm.deep : wm.text, bold: selected),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
