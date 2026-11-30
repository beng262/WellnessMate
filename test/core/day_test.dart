import 'package:flutter_test/flutter_test.dart';
import 'package:wellnessmate/core/day.dart';

void main() {
  test('dayKey pads months and days', () {
    expect(dayKey(DateTime(2026, 3, 7, 23, 59)), '2026-03-07');
  });

  test('dayFromKey reads a key back to local midnight', () {
    expect(dayFromKey('2026-11-29'), DateTime(2026, 11, 29));
  });

  test('shiftDay crosses month and year ends', () {
    expect(shiftDay('2026-12-31', 1), '2027-01-01');
    expect(shiftDay('2026-03-01', -1), '2026-02-28');
    expect(shiftDay('2028-03-01', -1), '2028-02-29');
  });

  test('keys sort in date order as plain strings', () {
    final keys = ['2026-11-02', '2026-10-30', '2027-01-01'];
    keys.sort();
    expect(keys, ['2026-10-30', '2026-11-02', '2027-01-01']);
  });

  test('nextMidnight is the start of the following day', () {
    expect(nextMidnight(DateTime(2026, 11, 29, 15, 30)), DateTime(2026, 11, 30));
  });
}
