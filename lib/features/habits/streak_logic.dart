/// Pure streak and level calculations for habits.
///
/// Dates are normalized to calendar dates (year, month, day) in UTC so time of
/// day and daylight saving transitions never affect day-by-day comparisons.
DateTime _dateOnly(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

/// Returns the current consecutive-day streak counting backward from [today]
/// (which defaults to `DateTime.now()`).
///
/// A day listed in [restDays] does not break the streak even if there is no
/// completion on that day. Uncompleted rest days preserve the streak without
/// adding to the completed-day count; completing a habit on a rest day still
/// counts as a completed day.
int calculateCurrentStreak(
  List<DateTime> completionDates, {
  List<DateTime> restDays = const [],
  DateTime? today,
}) {
  if (completionDates.isEmpty) {
    return 0;
  }

  final completedSet = completionDates.map(_dateOnly).toSet();
  final restSet = restDays.map(_dateOnly).toSet();
  final earliestCompletion = completedSet.reduce(
    (earliest, date) => date.isBefore(earliest) ? date : earliest,
  );

  var cursor = _dateOnly(today ?? DateTime.now());
  var streak = 0;

  while (!cursor.isBefore(earliestCompletion)) {
    if (completedSet.contains(cursor)) {
      streak++;
    } else if (!restSet.contains(cursor)) {
      break;
    }
    cursor = cursor.subtract(const Duration(days: 1));
  }

  return streak;
}

/// Returns a habit's level (1 to 5) based on its lifetime [totalCompletions].
///
/// Thresholds:
/// - Level 1: 0–6 completions
/// - Level 2: 7–20 completions
/// - Level 3: 21–49 completions
/// - Level 4: 50–99 completions
/// - Level 5: 100+ completions
///
/// Because levels depend on total completions rather than the current streak,
/// a missed day never lowers a habit's level.
int calculateLevel(int totalCompletions) {
  if (totalCompletions >= 100) return 5;
  if (totalCompletions >= 50) return 4;
  if (totalCompletions >= 21) return 3;
  if (totalCompletions >= 7) return 2;
  return 1;
}
