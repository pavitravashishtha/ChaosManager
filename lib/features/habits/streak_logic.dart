// Pure streak and level calculations for habits.

/// Maps [dateTime] to its UTC midnight habit-day given [dayStartHour] (0–23).
///
/// Timestamps before [dayStartHour] belong to the previous habit-day; using UTC
/// midnight for the bucket prevents daylight saving shifts during day math.
DateTime _habitDay(DateTime dateTime, int dayStartHour) {
  final calendarDate = DateTime.utc(dateTime.year, dateTime.month, dateTime.day);
  if (dateTime.hour < dayStartHour) {
    return calendarDate.subtract(const Duration(days: 1));
  }
  return calendarDate;
}

/// Walks backward day-by-day from [anchor] down to [earliest], counting
/// completed habit-days and skipping uncompleted [restSet] days without
/// breaking the streak.
int _streakEndingAt(
  DateTime anchor,
  DateTime earliest,
  Set<DateTime> completedSet,
  Set<DateTime> restSet,
) {
  var cursor = anchor;
  var streak = 0;

  while (!cursor.isBefore(earliest)) {
    if (completedSet.contains(cursor)) {
      streak++;
    } else if (!restSet.contains(cursor)) {
      break;
    }
    cursor = cursor.subtract(const Duration(days: 1));
  }

  return streak;
}

/// Returns the current consecutive-day streak counting backward from the active
/// anchor habit-day derived from [now] (defaults to `DateTime.now()`).
///
/// - [dayStartHour] (0–23, default `0`) defines the hour a new habit-day
///   begins. Any timestamp before [dayStartHour] belongs to the previous
///   habit-day. All comparisons (completions, [restDays], and [now]) use this
///   same habit-day bucketing.
/// - [graceHours] (default `8`) defines how many hours after a habit-day's
///   rollover boundary the new habit-day is not yet treated as a streak-
///   breaking miss. Within `[0, graceHours)` of rollover, if the current
///   habit-day has no completion yet, the previous habit-day is used as the
///   anchor; if the current habit-day is already completed, it counts
///   immediately.
/// - A habit-day listed in [restDays] does not break the streak even if there
///   is no completion on that day. Uncompleted rest days preserve the streak
///   without adding to the completed-day count; completing a habit on a rest
///   day still counts as a completed day.
int calculateCurrentStreak(
  List<DateTime> completionDates, {
  List<DateTime> restDays = const [],
  DateTime? now,
  int dayStartHour = 0,
  int graceHours = 8,
}) {
  RangeError.checkValueInInterval(dayStartHour, 0, 23, 'dayStartHour');
  RangeError.checkNotNegative(graceHours, 'graceHours');

  if (completionDates.isEmpty) {
    return 0;
  }

  final completedSet = completionDates
      .map((date) => _habitDay(date, dayStartHour))
      .toSet();
  final restSet = restDays
      .map((date) => _habitDay(date, dayStartHour))
      .toSet();
  final earliestCompletion = completedSet.reduce(
    (earliest, date) => date.isBefore(earliest) ? date : earliest,
  );

  final effectiveNow = now ?? DateTime.now();
  final currentHabitDay = _habitDay(effectiveNow, dayStartHour);
  final currentHabitDayStart = effectiveNow.isUtc
      ? DateTime.utc(
          currentHabitDay.year,
          currentHabitDay.month,
          currentHabitDay.day,
          dayStartHour,
        )
      : DateTime(
          currentHabitDay.year,
          currentHabitDay.month,
          currentHabitDay.day,
          dayStartHour,
        );

  final inGraceWindow =
      effectiveNow.difference(currentHabitDayStart) <
      Duration(hours: graceHours);

  final anchor = inGraceWindow && !completedSet.contains(currentHabitDay)
      ? currentHabitDay.subtract(const Duration(days: 1))
      : currentHabitDay;

  return _streakEndingAt(anchor, earliestCompletion, completedSet, restSet);
}

/// Returns the longest consecutive-day streak ever achieved across
/// [completionDates], reusing the same [dayStartHour] bucketing and
/// [restDays] bridging as [calculateCurrentStreak].
///
/// If [now] is provided, completions strictly after [now]'s habit-day are
/// ignored. [graceHours] is validated for API parity with
/// [calculateCurrentStreak].
int bestStreakEver(
  List<DateTime> completionDates, {
  List<DateTime> restDays = const [],
  DateTime? now,
  int dayStartHour = 0,
  int graceHours = 8,
}) {
  RangeError.checkValueInInterval(dayStartHour, 0, 23, 'dayStartHour');
  RangeError.checkNotNegative(graceHours, 'graceHours');

  if (completionDates.isEmpty) {
    return 0;
  }

  var completedSet = completionDates
      .map((date) => _habitDay(date, dayStartHour))
      .toSet();
  if (now != null) {
    final capDay = _habitDay(now, dayStartHour);
    completedSet = completedSet.where((d) => !d.isAfter(capDay)).toSet();
    if (completedSet.isEmpty) {
      return 0;
    }
  }

  final restSet = restDays
      .map((date) => _habitDay(date, dayStartHour))
      .toSet();
  final earliestCompletion = completedSet.reduce(
    (earliest, date) => date.isBefore(earliest) ? date : earliest,
  );

  var best = 0;
  for (final day in completedSet) {
    // Only evaluate run endpoints (days whose successor is not also completed).
    if (completedSet.contains(day.add(const Duration(days: 1)))) {
      continue;
    }
    final length =
        _streakEndingAt(day, earliestCompletion, completedSet, restSet);
    if (length > best) {
      best = length;
    }
  }
  return best;
}

/// Returns the percentage (`0.0` to `100.0`) of non-rest habit-days in the
/// inclusive window `[since, now]` that were completed, or `null` if [since]
/// is after [now] or every day in the window is a rest day (nothing was due).
double? completionRate(
  List<DateTime> completionDates,
  List<DateTime> restDays, {
  required DateTime since,
  required DateTime now,
  int dayStartHour = 0,
}) {
  RangeError.checkValueInInterval(dayStartHour, 0, 23, 'dayStartHour');

  final startDay = _habitDay(since, dayStartHour);
  final endDay = _habitDay(now, dayStartHour);
  if (startDay.isAfter(endDay)) {
    return null;
  }

  final completedSet = completionDates
      .map((date) => _habitDay(date, dayStartHour))
      .toSet();
  final restSet = restDays
      .map((date) => _habitDay(date, dayStartHour))
      .toSet();

  var eligibleDays = 0;
  var completedEligibleDays = 0;
  for (var day = startDay;
      !day.isAfter(endDay);
      day = day.add(const Duration(days: 1))) {
    if (restSet.contains(day)) {
      continue;
    }
    eligibleDays++;
    if (completedSet.contains(day)) {
      completedEligibleDays++;
    }
  }

  if (eligibleDays == 0) {
    return null;
  }
  return (completedEligibleDays / eligibleDays) * 100.0;
}

/// Streak and lifetime-completion milestone thresholds.
const List<int> streakMilestones = [7, 21, 50, 100];

/// Returns the highest milestone in [streakMilestones] crossed when moving
/// from [previousStreak] to [newStreak], or `null` if none was crossed.
int? crossedStreakMilestone(int previousStreak, int newStreak) {
  for (var i = streakMilestones.length - 1; i >= 0; i--) {
    final milestone = streakMilestones[i];
    if (previousStreak < milestone && newStreak >= milestone) {
      return milestone;
    }
  }
  return null;
}

/// Returns `true` only when [newStreak] just crossed one of the milestone
/// thresholds (`7`, `21`, `50`, or `100`) from below.
bool shouldCelebrate(int previousStreak, int newStreak) =>
    crossedStreakMilestone(previousStreak, newStreak) != null;

/// Builds a short milestone celebration message when a tick crosses a streak
/// threshold, a level threshold, or both; returns `null` otherwise.
String? celebrationMessage({
  required String habitName,
  required int previousStreak,
  required int newStreak,
  required int previousCompletions,
  required int newCompletions,
}) {
  final streakMilestone = crossedStreakMilestone(previousStreak, newStreak);
  final prevLevel = calculateLevel(previousCompletions);
  final nextLevel = calculateLevel(newCompletions);
  final leveledUp = nextLevel > prevLevel;

  if (streakMilestone != null && leveledUp) {
    return '$habitName: $streakMilestone-day streak! 🔥 Level up — Level $nextLevel!';
  }
  if (streakMilestone != null) {
    return '$habitName: $streakMilestone-day streak! 🔥';
  }
  if (leveledUp) {
    return '$habitName: Level up — Level $nextLevel!';
  }
  return null;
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
