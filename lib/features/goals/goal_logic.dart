import '../../core/day.dart';
import 'goal.dart';

/// A goal as it stands on a given day.
class DayGoal {
  const DayGoal(this.goal, {required this.done});

  final Goal goal;
  final bool done;
}

/// The goals that belong on [day]'s list, unfinished first, each in the order
/// it was added.
List<DayGoal> goalsForDay(List<Goal> goals, Set<String> doneIds, String day) {
  final result = <DayGoal>[];
  for (final goal in goals) {
    if (goal.archived || goal.title.isEmpty) continue;
    if (goal.startDay.compareTo(day) > 0) continue;
    if (!goal.repeatsDaily && goal.completedOn != null && goal.completedOn != day) {
      continue; // a one-off goal finished on an earlier day
    }
    final done = doneIds.contains(goal.id) || (!goal.repeatsDaily && goal.completedOn == day);
    result.add(DayGoal(goal, done: done));
  }
  int order(Goal g) => g.createdAt?.millisecondsSinceEpoch ?? 0;
  result.sort((a, b) {
    if (a.done != b.done) return a.done ? 1 : -1;
    return order(a.goal).compareTo(order(b.goal));
  });
  return result;
}

/// Consecutive days with at least one goal done, counting back from today.
/// A day that hasn't been finished yet doesn't break the streak, so the count
/// runs from yesterday until something is done today.
int currentStreak(Set<String> activeDays, String today) {
  var day = activeDays.contains(today) ? today : shiftDay(today, -1);
  var streak = 0;
  while (activeDays.contains(day)) {
    streak++;
    day = shiftDay(day, -1);
  }
  return streak;
}
