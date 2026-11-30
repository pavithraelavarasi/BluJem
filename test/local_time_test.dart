// Puzzles open at the phone's own 9 AM, 3 PM and 9 PM. Written with local
// times, so it holds in any time zone; run it with TZ=America/New_York too.
import 'package:blujem/core/slots.dart';
import 'package:blujem/models/puzzle.dart';
import 'package:flutter_test/flutter_test.dart';

Puzzle _at(String slot, DateTime publishAt) => Puzzle.fromJson({
  'id': '$slot-1',
  'publishDate': '2026-11-28',
  'slot': slot,
  'publishAt': publishAt.millisecondsSinceEpoch,
  'words': <Object>[],
});

void main() {
  test('the afternoon and night open at their time on this phone, whatever India stored', () {
    final indiaNine = DateTime.utc(2026, 11, 28, 15, 30); // 9 PM in India
    expect(_at('night', indiaNine).releasedAt, DateTime(2026, 11, 28, 21).toUtc());
    expect(_at('evening', DateTime.utc(2026, 11, 28, 9, 30)).releasedAt, DateTime(2026, 11, 28, 15).toUtc());
  });

  test('a morning one opens at 9 AM here, or when published if that is later', () {
    final nine = DateTime(2026, 11, 28, 9);
    final early = nine.subtract(const Duration(hours: 3, seconds: 7)).toUtc();
    expect(_at('morning', early).releasedAt, nine.toUtc());
    final late = nine.add(const Duration(hours: 2, seconds: 7)).toUtc();
    expect(_at('morning', late).releasedAt, late);
    // Stored on the whole minute: India's 9:00, a time, not a publish moment.
    expect(_at('morning', DateTime.utc(2026, 11, 28, 3, 30)).releasedAt, nine.toUtc());
  });

  test("the puzzle day is this phone's date", () {
    expect(puzzleDate(DateTime(2026, 11, 28, 22, 30)), '2026-11-28');
  });
}
