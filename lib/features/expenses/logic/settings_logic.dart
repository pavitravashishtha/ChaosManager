/// Pure-Dart 7-day calendar week range (`start` inclusive through `end`
/// inclusive, both truncated to midnight).
typedef WeekDateRange = ({DateTime start, DateTime end});

/// Formats integer [paise] as a decimal currency string (e.g. `84050` →
/// `"₹840.50"`, `-5000` → `"-₹50.00"`, `50` → `"₹0.50"`) using integer
/// arithmetic only (no `double`).
String formatPaise(int paise, {required String currencySymbol}) {
  final sign = paise < 0 ? '-' : '';
  final abs = paise.abs();
  final whole = abs ~/ 100;
  final fractional = (abs % 100).toString().padLeft(2, '0');
  return '$sign$currencySymbol$whole.$fractional';
}

/// Returns the [DateTime] (truncated to `00:00:00`) of the most recent day
/// matching [weekStartDay] (`1` = Monday through `7` = Sunday) on or before
/// [date].
///
/// Preserves whether [date] is UTC or local. Throws a [RangeError] if
/// [weekStartDay] is outside `1..7`.
DateTime startOfWeek(DateTime date, {required int weekStartDay}) {
  if (weekStartDay < DateTime.monday || weekStartDay > DateTime.sunday) {
    throw RangeError.range(
      weekStartDay,
      DateTime.monday,
      DateTime.sunday,
      'weekStartDay',
    );
  }

  final delta = (date.weekday - weekStartDay + 7) % 7;
  if (date.isUtc) {
    return DateTime.utc(date.year, date.month, date.day - delta);
  }
  return DateTime(date.year, date.month, date.day - delta);
}

/// Returns the full 7-day range containing [date] for the given
/// [weekStartDay] (`1` = Monday through `7` = Sunday).
///
/// Returns a pure-Dart `({DateTime start, DateTime end})` record (avoiding a
/// Flutter `DateTimeRange` dependency), where `start` is the first day of the
/// week at midnight and `end` is the 7th day (`start + 6` calendar days) at
/// midnight.
WeekDateRange weekRangeFor(DateTime date, {required int weekStartDay}) {
  final start = startOfWeek(date, weekStartDay: weekStartDay);
  final end = start.isUtc
      ? DateTime.utc(start.year, start.month, start.day + 6)
      : DateTime(start.year, start.month, start.day + 6);
  return (start: start, end: end);
}
