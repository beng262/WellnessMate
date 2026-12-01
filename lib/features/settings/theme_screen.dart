import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/theme/look_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../profile/profile_repository.dart';
import '../room/furniture.dart';
import '../room/room_scene.dart';

/// Choose Theme: the six colour themes, and adjustments for the room picture.
class ThemeScreen extends ConsumerStatefulWidget {
  const ThemeScreen({super.key});

  @override
  ConsumerState<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends ConsumerState<ThemeScreen> {
  late LookSettings _draft = ref.read(lookSettingsProvider);

  @override
  Widget build(BuildContext context) {
    final look = ref.watch(lookSettingsProvider);
    final current = look.theme;
    final profile = ref.watch(profileProvider).value;

    Widget slider(String label, double value, double min, double max, LookSettings Function(double) update) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(label, style: wmText(16, Colors.white)),
                const Spacer(),
                Text(value.toStringAsFixed(1), style: wmText(16, Colors.white.withValues(alpha: 0.8))),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                thumbColor: Colors.white,
                overlayColor: Colors.white.withValues(alpha: 0.2),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Slider(
                value: value,
                min: min,
                max: max,
                label: label,
                onChanged: (v) => setState(() => _draft = update(v)),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Choose Theme')),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [current.primary, current.secondary],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom),
          children: [
            Text('App Themes', style: wmText(24, Colors.white, bold: true)),
            const SizedBox(height: 20),
            for (final theme in AppColorTheme.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: _ThemeTile(
                  theme: theme,
                  selected: theme == current,
                  onTap: () => ref.read(lookSettingsProvider.notifier).setTheme(theme),
                ),
              ),
            const SizedBox(height: 25),
            Text('Background Customization', style: wmText(24, Colors.white, bold: true)),
            const SizedBox(height: 20),
            Container(
              height: 220,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: RoomScene(
                  setup: profile?.room ?? RoomSetup.starter,
                  morph: profile?.morph ?? AxoMorph.mist,
                  outfit: profile?.outfit ?? AxoOutfit.none,
                  look: _draft.copyWith(theme: current),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  slider('Brightness', _draft.brightness, 0.2, 2, (v) => _draft.copyWith(brightness: v)),
                  slider('Contrast', _draft.contrast, 0.2, 2, (v) => _draft.copyWith(contrast: v)),
                  slider('Saturation', _draft.saturation, 0, 2, (v) => _draft.copyWith(saturation: v)),
                  slider('Hue', _draft.hue, 0, 360, (v) => _draft.copyWith(hue: v)),
                  slider('Blur', _draft.blur, 0, 10, (v) => _draft.copyWith(blur: v)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    onPressed: () => setState(() => _draft = const LookSettings()),
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: context.wm.deep,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      textStyle: wmText(17, Colors.white, bold: true),
                    ),
                    onPressed: () {
                      ref.read(lookSettingsProvider.notifier).setBackground(_draft);
                      showMessage(context, 'Background settings applied!');
                    },
                    child: const Text('Apply to my room'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.theme, required this.selected, required this.onTap});

  final AppColorTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hex = (theme.primary.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    return Semantics(
      button: true,
      selected: selected,
      label: theme.label,
      excludeSemantics: true,
      child: Material(
        color: Colors.white.withValues(alpha: selected ? 0.3 : 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: selected ? const BorderSide(color: Colors.white, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: theme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.palette, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(theme.label, style: wmText(18, Colors.white, bold: selected)),
                      Text('Primary: #$hex', style: wmText(14, Colors.white.withValues(alpha: 0.8))),
                    ],
                  ),
                ),
                if (selected) const Icon(Icons.check_circle, color: Colors.white, size: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
