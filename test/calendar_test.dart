import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/tasks/calendar.dart';

void main() {
  test('a week runs from Monday to Sunday, across years', () {
    final days = weekDays(DateTime(2027, 1, 1)); // A Friday.

    expect(days, hasLength(7));
    expect(days.first, DateTime(2026, 12, 28));
    expect(days.last, DateTime(2027, 1, 3));
  });

  test('a month grid has blanks before the 1st and full weeks', () {
    final cells = monthCells(DateTime(2027, 1, 15));

    // 1 January 2027 is a Friday, so four blanks come first.
    expect(cells.take(4), everyElement(isNull));
    expect(cells[4], DateTime(2027, 1, 1));
    expect(cells.nonNulls, hasLength(31));
    expect(cells.length % 7, 0);
  });

  test('February has 29 days in a leap year', () {
    expect(monthCells(DateTime(2028, 2)).nonNulls, hasLength(29));
  });
}
