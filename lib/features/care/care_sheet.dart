import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../goals/goal_repository.dart';
import '../journal/journal_entry.dart';
import '../profile/profile_repository.dart';
import 'care.dart';

/// What was picked in the care sheet, for the room to act out.
enum CareChoice { snack, bath, play, breathe }

extension on Need {
  CareChoice get choice => CareChoice.values.byName(name);
}

Need? needFor(CareChoice c) => c == CareChoice.breathe ? null : Need.values.byName(c.name);

/// The care sheet: the axolotl's needs, a breathing break, how you feel
/// today, and a rest day. Nothing here is ever overdue.
Future<CareChoice?> showCareSheet(BuildContext context) {
  return showModalBottomSheet<CareChoice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _CareSheet(),
  );
}

class _CareSheet extends ConsumerWidget {
  const _CareSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final profile = ref.watch(profileProvider).value;
    final today = ref.watch(todayProvider);
    final record = ref.watch(dayRecordProvider(today)).value;
    final now = ref.watch(clockProvider)();
    final petName = profile?.petName ?? 'your axolotl';
    final care = profile?.care ?? CareState.fresh;

    void failed(Object e, StackTrace stack) => reportError(null, e, stack);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: wm.light, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 14),
          Text('Care for $petName', style: wmTitle(22, wm.deep)),
          const SizedBox(height: 2),
          Text('A little moment together. Nothing here is ever overdue.', style: wmText(14, wm.text)),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final need in Need.values) ...[
                if (need != Need.snack) const SizedBox(width: 10),
                Expanded(
                  child: _NeedTile(
                    need: need,
                    level: care.level(need, now),
                    onTap: () => Navigator.pop(context, need.choice),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _WideButton(
            icon: Icons.air_rounded,
            color: const Color(0xFF2FBF98),
            title: 'Breathe with $petName',
            subtitle: 'One slow minute, in and out together',
            onTap: () => Navigator.pop(context, CareChoice.breathe),
          ),
          const SizedBox(height: 18),
          Text('How are you feeling today?', style: wmTitle(17, wm.deep)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final mood in Mood.values)
                _MoodChoice(
                  mood: mood,
                  selected: record?.mood == mood.name,
                  onTap: () => ref.read(goalRepositoryProvider).setMood(today, mood.name).catchError(failed),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(18)),
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(
              children: [
                const Icon(Icons.bedtime_rounded, color: Color(0xFF6C6FE0)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rest day', style: wmText(16, wm.ink, bold: true)),
                      Text('No goals needed. Your streak stays.', style: wmText(13, wm.text)),
                    ],
                  ),
                ),
                Switch(
                  value: record?.rest ?? false,
                  onChanged: (v) => ref.read(goalRepositoryProvider).setRest(today, v).catchError(failed),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NeedTile extends StatelessWidget {
  const _NeedTile({required this.need, required this.level, required this.onTap});

  final Need need;
  final double level;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      label: '${need.label}, ${(level * 100).round()} percent. ${need.verb}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: need.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                SizedBox.square(
                  dimension: 58,
                  child: CustomPaint(
                    painter: NeedRing(level, need.color),
                    child: Center(child: Icon(need.icon, color: need.color, size: 26)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(need.label, style: wmText(13, wm.ink, bold: true)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: need.color, borderRadius: BorderRadius.circular(12)),
                  child: Text(need.verb, style: wmText(13, Colors.white, bold: true)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A ring that fills as a need is met.
class NeedRing extends CustomPainter {
  NeedRing(this.level, this.color);

  final double level;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.1;
    final track = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(stroke / 2), 0, 2 * math.pi, false, track);
    canvas.drawArc(rect.deflate(stroke / 2), -math.pi / 2, 2 * math.pi * level, false, fill);
  }

  @override
  bool shouldRepaint(NeedRing old) => old.level != level || old.color != color;
}

class _WideButton extends StatelessWidget {
  const _WideButton({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: wmText(16, wm.ink, bold: true)),
                    Text(subtitle, style: wmText(13, wm.text)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodChoice extends StatelessWidget {
  const _MoodChoice({required this.mood, required this.selected, required this.onTap});

  final Mood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      selected: selected,
      label: mood.label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: selected ? wm.light : wm.foam,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? wm.deep : Colors.transparent, width: 2),
          ),
          child: Image.asset(mood.asset, width: 38, height: 38),
        ),
      ),
    );
  }
}
