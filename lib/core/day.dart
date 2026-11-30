/// Calendar days as `yyyy-MM-dd` keys in the user's local time.
///
/// Goals reset at local midnight, so everything that asks "which day is
/// this?" goes through here instead of comparing raw [DateTime]s.
library;

String dayKey(DateTime time) {
  final y = time.year.toString().padLeft(4, '0');
  final m = time.month.toString().padLeft(2, '0');
  final d = time.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime dayFromKey(String key) {
  final parts = key.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

/// The key [days] days after [key] (negative goes back). Built from calendar
/// fields rather than adding hours, so daylight-saving changes can't skip a day.
String shiftDay(String key, int days) {
  final date = dayFromKey(key);
  return dayKey(DateTime(date.year, date.month, date.day + days));
}

/// The next local midnight after [time].
DateTime nextMidnight(DateTime time) => DateTime(time.year, time.month, time.day + 1);
