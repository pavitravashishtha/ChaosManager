/// Date helpers for the week and month views. Weeks start on Monday.
///
/// Days are built with DateTime(year, month, day), which rolls over into the
/// next or previous month by itself.
library;

/// The seven days of the week that contains [day].
List<DateTime> weekDays(DateTime day) => [
      for (var i = 0; i < 7; i++)
        DateTime(day.year, day.month, day.day - (day.weekday - 1) + i),
    ];

/// The cells of a month grid. null is a blank cell before or after the month.
List<DateTime?> monthCells(DateTime month) {
  final blanks = DateTime(month.year, month.month).weekday - 1;
  // Day 0 of the next month is the last day of this one.
  final length = DateTime(month.year, month.month + 1, 0).day;
  final cells = <DateTime?>[
    for (var i = 0; i < blanks; i++) null,
    for (var d = 1; d <= length; d++) DateTime(month.year, month.month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}
