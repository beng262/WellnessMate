import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The axolotl's three little needs. They're a reason to stop by for a
/// moment of play, never a chore: they only ever settle to "a bit peckish",
/// and nothing bad happens if they're left.
enum Need {
  snack(
    'Snack',
    'Feed',
    Icons.set_meal_rounded,
    Color(0xFFFF8A5B),
    'Snack time! Maybe grab something for yourself too.',
  ),
  bath(
    'Bubble bath',
    'Clean',
    Icons.bubble_chart_rounded,
    Color(0xFF26B5C7),
    'Fresh water! How about a glass for you?',
  ),
  play(
    'Play',
    'Play',
    Icons.sports_volleyball_rounded,
    Color(0xFFB57BEA),
    'That was fun! A little stretch for you too?',
  );

  const Need(this.label, this.verb, this.icon, this.color, this.line);

  final String label;
  final String verb;
  final IconData icon;
  final Color color;

  /// What the axolotl says after, nudging you to look after yourself too.
  final String line;

  String get field => '${name}At';
}

/// When each need was last looked after. Levels are worked out from the
/// time, so nothing has to be written as they drift.
@immutable
class CareState {
  const CareState([this._last = const {}]);

  static const fresh = CareState();

  final Map<Need, DateTime> _last;

  /// Full after care, easing down over about a day to a resting 30%, and
  /// never lower. Never looked after yet: a friendly 60%.
  double level(Need need, DateTime now) {
    final at = _last[need];
    if (at == null) return 0.6;
    final hours = now.difference(at).inMinutes / 60;
    return (1 - hours / 30).clamp(0.3, 1.0).toDouble();
  }

  /// The need that would most like attention, if any is below half.
  Need? wants(DateTime now) {
    Need? lowest;
    for (final n in Need.values) {
      if (level(n, now) < 0.5 && (lowest == null || level(n, now) < level(lowest, now))) lowest = n;
    }
    return lowest;
  }

  CareState caredFor(Need need, DateTime at) => CareState({..._last, need: at});

  factory CareState.fromMap(Object? data) {
    if (data is! Map) return fresh;
    final last = <Need, DateTime>{};
    for (final n in Need.values) {
      final v = data[n.field];
      if (v is Timestamp) last[n] = v.toDate();
      if (v is DateTime) last[n] = v;
    }
    return CareState(last);
  }

  @override
  bool operator ==(Object other) => other is CareState && mapEquals(other._last, _last);

  @override
  int get hashCode => Object.hashAllUnordered(_last.entries.map((e) => Object.hash(e.key, e.value)));
}
