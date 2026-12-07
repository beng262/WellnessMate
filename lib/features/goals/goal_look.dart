import 'package:material_ui/material_ui.dart';

/// An icon and a colour for a goal, picked from words in its title, so the
/// list reads at a glance instead of as a column of white pills.
class GoalLook {
  const GoalLook(this.icon, this.color);

  final IconData icon;
  final Color color;
}

const _looks = <(List<String>, GoalLook)>[
  (
    ['language', 'word', 'vocab', 'sentence', 'podcast', 'practise', 'practice', 'duolingo'],
    GoalLook(Icons.translate_rounded, Color(0xFF5B8DEF)),
  ),
  (['water', 'drink', 'hydrat'], GoalLook(Icons.water_drop_rounded, Color(0xFF3D9BFF))),
  (['medic', 'pill', 'vitamin'], GoalLook(Icons.medication_rounded, Color(0xFFE5677F))),
  (['meditat', 'breath', 'calm', 'relax', 'mindful'], GoalLook(Icons.spa_rounded, Color(0xFF2FBF98))),
  (
    ['stretch', 'yoga', 'exercise', 'squat', 'workout', 'gym', 'push-up', 'pushup'],
    GoalLook(Icons.self_improvement_rounded, Color(0xFF8B7CF6)),
  ),
  (['walk', 'outside', 'step', 'run', 'sun', 'fresh air', 'jog'], GoalLook(Icons.wb_sunny_rounded, Color(0xFFF5A524))),
  (
    ['read', 'book', 'page', 'study', 'homework', 'learn', 'focus', 'desk', 'top 3'],
    GoalLook(Icons.menu_book_rounded, Color(0xFF5B8DEF)),
  ),
  (['sleep', 'bed', 'nap', 'midnight', 'rest'], GoalLook(Icons.bedtime_rounded, Color(0xFF6C6FE0))),
  (
    ['eat', 'fruit', 'veg', 'meal', 'cook', 'breakfast', 'lunch', 'dinner'],
    GoalLook(Icons.restaurant_rounded, Color(0xFFFF8A5B)),
  ),
  (
    ['call', 'text', 'friend', 'mom', 'dad', 'family', 'love', 'hug'],
    GoalLook(Icons.favorite_rounded, Color(0xFFFF6FA0)),
  ),
  (
    ['tidy', 'clean', 'laundry', 'dish', 'corner', 'rubbish', 'trash'],
    GoalLook(Icons.cleaning_services_rounded, Color(0xFF26B5C7)),
  ),
  (['diary', 'journal', 'write'], GoalLook(Icons.edit_note_rounded, Color(0xFFB57BEA))),
  (['music', 'sing', 'guitar', 'piano', 'song'], GoalLook(Icons.music_note_rounded, Color(0xFFEC6FCF))),
];

const _fallback = GoalLook(Icons.star_rounded, Color(0xFFFFB12E));

final _patterns = [
  for (final (words, look) in _looks)
    // Words must start a word, so "bread" isn't reading and "great" isn't eating.
    (RegExp('\\b(${words.map(RegExp.escape).join('|')})'), look),
];

GoalLook goalLook(String title) {
  final t = title.toLowerCase();
  for (final (pattern, look) in _patterns) {
    if (pattern.hasMatch(t)) return look;
  }
  return _fallback;
}
