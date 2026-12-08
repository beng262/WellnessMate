import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/comfort_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';

/// Comfort: switches that make the app calmer and easier to follow. Each
/// says plainly what it does, and changes happen straight away.
class ComfortScreen extends ConsumerWidget {
  const ComfortScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final c = ref.watch(comfortProvider);
    final set = ref.read(comfortProvider.notifier);

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Row(
                children: [
                  BackArrowButton(onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 16),
                  Semantics(header: true, child: Text('Comfort', style: wmTitle(24, Colors.white))),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Make the app calmer and easier to follow. Change these any time.',
                  style: wmText(15, Colors.white),
                ),
              ),
              const SizedBox(height: 16),
              _Group(
                title: 'Senses',
                children: [
                  _Switch(
                    icon: Icons.motion_photos_paused_rounded,
                    tint: const Color(0xFF8B7CF6),
                    title: 'Calm motion',
                    detail: 'Everything holds still. No bobbing, bubbles or sparkles.',
                    value: c.calmMotion,
                    onChanged: set.setCalmMotion,
                  ),
                  _Switch(
                    icon: Icons.vibration_rounded,
                    tint: const Color(0xFFFF8A5B),
                    title: 'Buzzes',
                    detail: 'A small vibration when you tick a goal or buy something.',
                    value: c.buzzes,
                    onChanged: set.setBuzzes,
                  ),
                  _Switch(
                    icon: Icons.chat_bubble_outline_rounded,
                    tint: const Color(0xFF2FBF98),
                    title: 'Quiet axolotl',
                    detail: 'Your axolotl only talks when you tap it or finish something.',
                    value: c.quietAxo,
                    onChanged: set.setQuietAxo,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Group(
                title: 'Focus',
                children: [
                  _Switch(
                    icon: Icons.filter_1_rounded,
                    tint: wm.deep,
                    title: 'One goal at a time',
                    detail: 'Home shows only your next goal. You can still see the rest.',
                    value: c.oneAtATime,
                    onChanged: set.setOneAtATime,
                  ),
                  _Switch(
                    icon: Icons.local_fire_department_rounded,
                    tint: const Color(0xFFF5A524),
                    title: 'Hide streaks',
                    detail: 'No day counts anywhere, so a missed day is just a day.',
                    value: c.hideStreaks,
                    onChanged: set.setHideStreaks,
                  ),
                  _Link(
                    icon: Icons.timer_rounded,
                    tint: const Color(0xFFFF6FA0),
                    title: 'Focus timer',
                    detail: 'Work on one thing while your axolotl sits with you.',
                    onTap: () => context.push(Routes.focus),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Text size follows your phone. Make it bigger in your phone\'s display settings.',
                  style: wmText(13, Colors.white.withValues(alpha: 0.9)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Semantics(header: true, child: Text(title, style: wmText(14, Colors.white, bold: true))),
        ),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, indent: 60, color: wm.track),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.tint});

  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
      child: Icon(icon, size: 19, color: tint),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({
    required this.icon,
    required this.tint,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              _Tile(icon: icon, tint: tint),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: wmText(16, wm.deep, bold: true)),
                    const SizedBox(height: 2),
                    Text(detail, style: wmText(13, wm.text)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: value,
                onChanged: onChanged,
                activeTrackColor: wm.deep,
                inactiveTrackColor: wm.track,
                inactiveThumbColor: Colors.white,
                trackOutlineColor: WidgetStatePropertyAll(wm.mist),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.icon, required this.tint, required this.title, required this.detail, required this.onTap});

  final IconData icon;
  final Color tint;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      label: '$title. $detail',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            children: [
              _Tile(icon: icon, tint: tint),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: wmText(16, wm.deep, bold: true)),
                    const SizedBox(height: 2),
                    Text(detail, style: wmText(13, wm.text)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 24, color: wm.base),
            ],
          ),
        ),
      ),
    );
  }
}
