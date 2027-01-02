import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../contracts/task_provider.dart';
import '../../data/database.dart';
import '../../data/database_provider.dart';
import 'streak_logic.dart';

export 'streak_logic.dart' show bestStreakEver, completionRate;

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Returns a key unique to [habit] and the calendar day of [now], e.g.
/// `"<habitId>|2026-12-31"`. A new calendar day always yields a new key.
String dayKeyFor(Habit habit, DateTime now) {
  final day = _dateOnly(now);
  final mm = day.month.toString().padLeft(2, '0');
  final dd = day.day.toString().padLeft(2, '0');
  return '${habit.id}|${day.year}-$mm-$dd';
}

/// Returns the habits whose [dayKeyFor] for [now] is not yet in
/// [ensuredKeys], i.e. habits that still need `ensureTodayInstance` today.
///
/// Pure: does not modify [ensuredKeys].
List<Habit> habitsNeedingEnsure(
  Iterable<Habit> habits,
  Set<String> ensuredKeys,
  DateTime now,
) {
  return habits.where((h) => !ensuredKeys.contains(dayKeyFor(h, now))).toList();
}

/// Whether [now] falls on a different calendar day than [previous].
bool hasCalendarDayChanged(DateTime previous, DateTime now) =>
    _dateOnly(previous) != _dateOnly(now);

/// Clock source for Habits logic and UI; override in tests for deterministic
/// time control across midnight boundaries.
final habitClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Watches all active (non-deleted, non-archived) habits from Drift.
///
/// A habit with `endDate` on or before today is treated as archived and
/// excluded from the default list.
final habitsStreamProvider = StreamProvider<List<Habit>>((ref) {
  final db = ref.watch(databaseProvider);
  final today = _dateOnly(ref.watch(habitClockProvider)());
  return (db.select(db.habits)
        ..where(
          (h) =>
              h.deleted.equals(false) &
              (h.endDate.isNull() | h.endDate.isBiggerThanValue(today)),
        )
        ..orderBy([(h) => OrderingTerm.asc(h.startDate)]))
      .watch();
});

/// Watches archived (non-deleted, `endDate <= today`) habits from Drift.
final archivedHabitsStreamProvider = StreamProvider<List<Habit>>((ref) {
  final db = ref.watch(databaseProvider);
  final today = _dateOnly(ref.watch(habitClockProvider)());
  return (db.select(db.habits)
        ..where(
          (h) =>
              h.deleted.equals(false) &
              h.endDate.isNotNull() &
              h.endDate.isSmallerOrEqualValue(today),
        )
        ..orderBy([(h) => OrderingTerm.desc(h.endDate)]))
      .watch();
});

/// Watches all task instances belonging to a given habit.
final habitTasksStreamProvider =
    StreamProvider.family<List<TaskItem>, String>((ref, habitId) {
  return ref.watch(taskContractProvider).watchForHabit(habitId);
});

/// Watches completion dates (`done == true`) for a given habit.
final habitCompletionDatesProvider =
    StreamProvider.family<List<DateTime>, String>((ref, habitId) {
  return ref.watch(habitsRepositoryProvider).habitCompletionDates(habitId);
});

/// Repository encapsulating Habits database queries and task-contract wiring.
final habitsRepositoryProvider = Provider<HabitsRepository>((ref) {
  return HabitsRepository(
    db: ref.watch(databaseProvider),
    taskContract: ref.watch(taskContractProvider),
  );
});

class HabitsRepository {
  HabitsRepository({
    required this.db,
    required this.taskContract,
  });

  final AppDatabase db;
  final TaskContract taskContract;

  /// Returns whether [habit] is scheduled for the calendar day of [date].
  ///
  /// `habit.weekdays` uses digits `"1"` (Monday) through `"7"` (Sunday).
  bool isDueOn(Habit habit, DateTime date) {
    final day = _dateOnly(date);
    final start = _dateOnly(habit.startDate);
    if (day.isBefore(start)) return false;

    final end = habit.endDate == null ? null : _dateOnly(habit.endDate!);
    if (end != null && day.isAfter(end)) return false;

    return habit.weekdays.contains(day.weekday.toString());
  }

  /// Ensures a task instance exists for today if [habit] is due today.
  ///
  /// Relies on [TaskContract.add]'s built-in deduplication by `(habitId, date)`.
  Future<void> ensureTodayInstance(Habit habit, {DateTime? now}) async {
    final today = _dateOnly(now ?? DateTime.now());
    if (!isDueOn(habit, today)) return;

    await taskContract.add(
      habit.name,
      date: today,
      habitId: habit.id,
    );
  }

  /// Streams completion dates for [habitId] (`done == true`, non-null date),
  /// ready to pass to `calculateCurrentStreak`.
  Stream<List<DateTime>> habitCompletionDates(String habitId) {
    return taskContract.watchForHabit(habitId).map(
          (tasks) => tasks
              .where((t) => t.done && t.date != null)
              .map((t) => t.date!)
              .toList(),
        );
  }

  /// Inserts a new habit into the local Drift `Habits` table.
  Future<void> addHabit({
    required String name,
    String weekdays = '1234567',
    DateTime? startDate,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    await db.into(db.habits).insert(
          HabitsCompanion.insert(
            name: trimmed,
            weekdays: Value(weekdays),
            startDate: _dateOnly(startDate ?? DateTime.now()),
          ),
        );
  }

  /// Updates an existing habit's [name] in place.
  ///
  /// Weekdays are intentionally immutable after creation so editing a habit
  /// never retroactively alters past rest-day history.
  Future<void> updateHabit(
    String habitId, {
    required String name,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    await (db.update(db.habits)..where((h) => h.id.equals(habitId))).write(
      HabitsCompanion(
        name: Value(trimmed),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  /// Archives a habit by setting `endDate` to today (history is preserved).
  Future<void> archiveHabit(String habitId, {DateTime? now}) async {
    final today = _dateOnly(now ?? DateTime.now());
    await (db.update(db.habits)..where((h) => h.id.equals(habitId))).write(
      HabitsCompanion(
        endDate: Value(today),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  /// Marks a habit's task instance done/undone through [TaskContract].
  Future<void> setTaskDone(String taskId, bool done) {
    return taskContract.setDone(taskId, done);
  }

  /// Gathers current streak, best streak ever, 30-day completion rate, and
  /// total lifetime completions for [habit] from its [tasks].
  HabitSummaryStats summaryStatsFor(
    Habit habit,
    List<TaskItem> tasks, {
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final today = _dateOnly(at);
    final completionDates = tasks
        .where((t) => t.done && t.date != null)
        .map((t) => t.date!)
        .toList();

    final thirtyDaysAgo = DateTime(today.year, today.month, today.day - 29);
    final habitStart = _dateOnly(habit.startDate);
    final windowStart =
        habitStart.isAfter(thirtyDaysAgo) ? habitStart : thirtyDaysAgo;

    final allRestDays = restDaysForHabit(
      habit,
      [habitStart, windowStart, ...completionDates],
      now: at,
    );

    return (
      currentStreak: calculateCurrentStreak(
        completionDates,
        restDays: allRestDays,
        now: at,
      ),
      bestStreak: bestStreakEver(
        completionDates,
        restDays: allRestDays,
        now: at,
      ),
      completionRate30Days: completionRate(
        completionDates,
        allRestDays,
        since: windowStart,
        now: at,
      ),
      totalCompletions: completionDates.length,
    );
  }
}

/// Summary stats shown per habit on the all-habits stats screen.
typedef HabitSummaryStats = ({
  int currentStreak,
  int bestStreak,
  double? completionRate30Days,
  int totalCompletions,
});

// TODO: once dayStartHour becomes configurable, bucket rest days through
// the same _habitDay logic as streak_logic.dart, or they'll disagree.
/// Computes unscheduled weekdays between the earliest completion and [now]
/// so custom weekday habits do not break streaks on off-days.
List<DateTime> restDaysForHabit(
  Habit habit,
  List<DateTime> completionDates, {
  DateTime? now,
}) {
  if (completionDates.isEmpty || habit.weekdays.length >= 7) {
    return const [];
  }

  final today = _dateOnly(now ?? DateTime.now());
  final earliest = completionDates
      .map(_dateOnly)
      .reduce((a, b) => a.isBefore(b) ? a : b);

  final restDays = <DateTime>[];
  var cursor = earliest;
  while (!cursor.isAfter(today)) {
    if (!habit.weekdays.contains(cursor.weekday.toString())) {
      restDays.add(cursor);
    }
    cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
  }
  return restDays;
}

/// Current streak, level, and lifetime completion count for a habit.
typedef HabitStats = ({int streak, int level, int totalDone});

/// Computes [HabitStats] for [habit] from its task instances.
HabitStats habitStatsFor(
  Habit habit,
  List<TaskItem> tasks, {
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final completions = tasks
      .where((t) => t.done && t.date != null)
      .map((t) => t.date!)
      .toList();
  final streak = calculateCurrentStreak(
    completions,
    restDays: restDaysForHabit(habit, completions, now: at),
    now: at,
  );
  return (
    streak: streak,
    level: calculateLevel(completions.length),
    totalDone: completions.length,
  );
}

/// Status of one calendar day in a habit's history.
enum HabitDayStatus { completed, missed, rest, pending }

class HabitDay {
  const HabitDay(this.date, this.status);

  final DateTime date;
  final HabitDayStatus status;
}

/// Builds a day-by-day history for [habit], oldest first.
///
/// Covers the last [maxDays] days ending today (or at the habit's `endDate`
/// if earlier), but never before `startDate`. Rest days come from
/// [restDaysForHabit]. Today, if not yet completed and not a rest day, is
/// [HabitDayStatus.pending] rather than missed.
List<HabitDay> buildHabitHistory(
  Habit habit,
  List<DateTime> completionDates, {
  DateTime? now,
  int maxDays = 90,
}) {
  final today = _dateOnly(now ?? DateTime.now());
  var last = today;
  if (habit.endDate != null) {
    final end = _dateOnly(habit.endDate!);
    if (end.isBefore(last)) last = end;
  }
  final windowStart = DateTime(last.year, last.month, last.day - (maxDays - 1));
  final start = _dateOnly(habit.startDate);
  final first = start.isAfter(windowStart) ? start : windowStart;
  if (first.isAfter(last)) return const [];

  final completed = completionDates.map(_dateOnly).toSet();
  // Seeding with `first` makes restDaysForHabit cover the whole window.
  final rest = restDaysForHabit(habit, [first, ...completionDates], now: last)
      .map(_dateOnly)
      .toSet();

  final days = <HabitDay>[];
  for (var d = first;
      !d.isAfter(last);
      d = DateTime(d.year, d.month, d.day + 1)) {
    final HabitDayStatus status;
    if (completed.contains(d)) {
      status = HabitDayStatus.completed;
    } else if (rest.contains(d)) {
      status = HabitDayStatus.rest;
    } else if (d == today) {
      status = HabitDayStatus.pending;
    } else {
      status = HabitDayStatus.missed;
    }
    days.add(HabitDay(d, status));
  }
  return days;
}
