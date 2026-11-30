import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/day.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/feedback.dart';
import 'goal.dart';
import 'goal_repository.dart';

/// A month at a glance: days with goals done are filled in, deeper for busier
/// days. Tap a day to see what got done.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  late DateTime _month;
  late String _selected;

  @override
  void initState() {
    super.initState();
    final today = dayFromKey(ref.read(todayProvider));
    _month = DateTime(today.year, today.month);
    _selected = dayKey(today);
  }

  void _shiftMonth(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final records = ref.watch(monthRecordsProvider(dayKey(_month)));
    final text = Theme.of(context).textTheme;
    final isCurrentMonth = dayKey(_month).substring(0, 7) == today.substring(0, 7);

    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _shiftMonth(-1),
              ),
              Expanded(
                child: Text(
                  DateFormat.yMMMM().format(_month),
                  textAlign: TextAlign.center,
                  style: text.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: isCurrentMonth ? null : () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          switch (records) {
            AsyncError() => ErrorView(onRetry: () => ref.invalidate(monthRecordsProvider(dayKey(_month)))),
            AsyncData(:final value) => _MonthGrid(
              month: _month,
              today: today,
              selected: _selected,
              records: value,
              onSelect: (day) => setState(() => _selected = day),
            ),
            _ => const SizedBox(height: 300, child: Center(child: CircularProgressIndicator())),
          },
          const SizedBox(height: 24),
          Text(DateFormat.MMMMEEEEd().format(dayFromKey(_selected)), style: text.titleMedium),
          const SizedBox(height: 8),
          _DayDetail(
            record: switch (records) {
              AsyncData(:final value) => value[_selected],
              _ => null,
            },
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.records,
    required this.onSelect,
  });

  final DateTime month;
  final String today;
  final String selected;
  final Map<String, DayRecord> records;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pond = context.pond;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final symbols = DateFormat.E(locale);
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex; // 0 = Sunday
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = (DateTime(month.year, month.month, 1).weekday % 7 - firstWeekday) % 7;

    final busiest = records.values.fold<int>(1, (m, r) => r.done.length > m ? r.done.length : m);

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    // 2023-01-01 was a Sunday.
                    symbols.format(DateTime(2023, 1, 1 + (firstWeekday + i) % 7)).characters.first,
                    style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var i = 0; i < leading; i++) const SizedBox.shrink(),
            for (var d = 1; d <= daysInMonth; d++)
              Builder(
                builder: (context) {
                  final key = dayKey(DateTime(month.year, month.month, d));
                  final count = records[key]?.done.length ?? 0;
                  final future = key.compareTo(today) > 0;
                  final isSelected = key == selected;
                  final strength = count == 0 ? 0.0 : 0.35 + 0.65 * (count / busiest);
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label:
                        '${DateFormat.MMMMd().format(DateTime(month.year, month.month, d))}, '
                        '${count == 0 ? 'nothing done' : '$count done'}',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: future ? null : () => onSelect(key),
                      child: Container(
                        decoration: BoxDecoration(
                          color: count == 0 ? null : Color.lerp(pond.water, scheme.primary, strength - 0.35),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? scheme.onSurface
                                : key == today
                                ? scheme.primary
                                : Colors.transparent,
                            width: isSelected ? 2 : 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$d',
                          style: text.bodyMedium?.copyWith(
                            color: future
                                ? scheme.onSurfaceVariant.withValues(alpha: 0.4)
                                : count > 0 && strength > 0.7
                                ? scheme.onPrimary
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _DayDetail extends StatelessWidget {
  const _DayDetail({required this.record});

  final DayRecord? record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = record?.done.values.toList() ?? const [];
    if (done.isEmpty) {
      return Text(
        'Nothing marked done. Rest days count too.',
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    return Card(
      child: Column(
        children: [
          for (final title in done)
            ListTile(
              leading: Icon(Icons.check_circle, color: scheme.primary),
              title: Text(title),
            ),
        ],
      ),
    );
  }
}
