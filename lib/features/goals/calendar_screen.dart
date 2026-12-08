import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/day.dart';
import '../../core/providers.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../../core/widgets/wm_icons.dart';
import 'goal.dart';
import 'goal_repository.dart';

/// The calendar: pick a day to see the goals you finished on it.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late String _selected = ref.read(todayProvider);
  late DateTime _month = _firstOfMonth(dayFromKey(_selected));

  static DateTime _firstOfMonth(DateTime d) => DateTime(d.year, d.month);

  void _moveMonth(int by) {
    setState(() {
      _month = DateTime(_month.year, _month.month + by);
      _selected = dayKey(_month);
    });
  }

  /// Un-ticks a goal finished today, if it's still on the list.
  void _undo(String goalId) {
    final today = ref.read(todayProvider);
    if (_selected != today) return;
    final goals = ref.read(goalsProvider).value ?? const <Goal>[];
    final goal = goals.where((g) => g.id == goalId).firstOrNull;
    if (goal == null) return;
    ref
        .read(goalRepositoryProvider)
        .setDone(goal, day: today, done: false)
        .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    showMessage(context, '"${goal.title}" is back on today\'s list.');
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final today = ref.watch(todayProvider);
    final month = ref.watch(monthRecordsProvider(dayKey(_month)));
    final records = month.value ?? const <String, DayRecord>{};
    final finished = records[_selected]?.done ?? const <String, String>{};

    // The days sit closer together on a narrow phone, so each still has
    // room for its circle.
    final gap = MediaQuery.sizeOf(context).width < 360 ? 4.0 : 10.0;

    // Monday first, with blanks before the 1st.
    final blanks = _month.weekday - 1;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: BackArrowButton(onPressed: () => context.pop()),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconTap(
                      icon: Icons.chevron_left_rounded,
                      label: 'Previous month',
                      size: 30,
                      onPressed: () => _moveMonth(-1),
                    ),
                    Semantics(
                      header: true,
                      child: Text(DateFormat('MMMM yyyy').format(_month), style: wmText(18, wm.deep)),
                    ),
                    IconTap(
                      icon: Icons.chevron_right_rounded,
                      label: 'Next month',
                      size: 30,
                      onPressed: () => _moveMonth(1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      // In columns as wide as the days under them, all in
                      // one size: as big as the widest, WED, has room for.
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final column = (box.maxWidth - 6 * gap) / 7;
                          final size = math.min(MediaQuery.textScalerOf(context).scale(14), column / 2.6);
                          return Row(
                            children: [
                              for (final (i, label) in const [
                                'MON',
                                'TUE',
                                'WED',
                                'THU',
                                'FRI',
                                'SAT',
                                'SUN',
                              ].indexed) ...[
                                if (i > 0) SizedBox(width: gap),
                                Expanded(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.visible,
                                    textAlign: TextAlign.center,
                                    textScaler: TextScaler.noScaling,
                                    style: wmText(size, wm.bar),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: gap,
                          mainAxisExtent: 36,
                        ),
                        itemCount: blanks + daysInMonth,
                        itemBuilder: (context, index) {
                          if (index < blanks) return const SizedBox.shrink();
                          final date = DateTime(_month.year, _month.month, index - blanks + 1);
                          final key = dayKey(date);
                          final selected = key == _selected;
                          final active = records[key]?.isActive ?? false;
                          final isToday = key == today;
                          return Semantics(
                            button: true,
                            selected: selected,
                            label:
                                '${DateFormat.MMMMd().format(date)}${isToday ? ', today' : ''}'
                                '${active ? ', goals finished' : ''}',
                            onTap: () => setState(() => _selected = key),
                            excludeSemantics: true,
                            child: GestureDetector(
                              onTap: () => setState(() => _selected = key),
                              child: Center(
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: selected ? wm.deep : null,
                                    border: isToday && !selected ? Border.all(color: wm.deep, width: 1.5) : null,
                                  ),
                                  // Shrunk to stay inside its circle with big text.
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('${date.day}', style: wmText(16, selected ? Colors.white : wm.ink)),
                                        // A small dot under days with something finished.
                                        Container(
                                          width: 4,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: active ? (selected ? Colors.white : wm.deep) : Colors.transparent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, size: 24, color: wm.deep),
                    const SizedBox(width: 10),
                    Text(
                      finished.length == 1 ? '1 goal finished!' : '${finished.length} goals finished!',
                      style: wmText(14, wm.ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: switch (month) {
                  AsyncError() => ErrorView(
                    light: true,
                    onRetry: () => ref.invalidate(monthRecordsProvider(dayKey(_month))),
                  ),
                  AsyncData() when finished.isEmpty => Padding(
                    padding: const EdgeInsets.only(bottom: 60),
                    child: Center(
                      child: Text(
                        _selected == today ? 'Nothing finished yet today.' : 'No goals finished this day.',
                        style: wmText(16, Colors.white),
                      ),
                    ),
                  ),
                  AsyncData() => ListView(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
                    children: [
                      for (final entry in finished.entries)
                        _FinishedGoal(
                          title: entry.value,
                          onPressed: _selected == today ? () => _undo(entry.key) : null,
                        ),
                    ],
                  ),
                  _ => const Center(child: CircularProgressIndicator(color: Colors.white)),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A finished goal, crossed out.
class _FinishedGoal extends StatelessWidget {
  const _FinishedGoal({required this.title, required this.onPressed});

  final String title;

  /// Puts it back on today's list. Null for past days.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      constraints: const BoxConstraints(minHeight: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          VectorIcon(WmIcon.dots, size: 14, color: wm.pale),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: wmText(14, wm.text, decoration: TextDecoration.lineThrough).copyWith(
                  fontWeight: FontWeight.w500,
                  decorationColor: wm.ink,
                ),
              ),
            ),
          ),
          if (onPressed != null)
            RoundIconButton(icon: Icons.check_rounded, label: 'Not done yet: "$title"', size: 28, onPressed: onPressed)
          else
            const Padding(
              padding: EdgeInsets.all(8),
              child: RoundIconButton(icon: Icons.check_rounded, label: 'Done', size: 28, onPressed: null),
            ),
        ],
      ),
    );
  }
}
