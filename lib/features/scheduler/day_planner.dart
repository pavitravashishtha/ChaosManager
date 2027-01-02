/// Fits tasks into the free time around fixed slots. Nothing is saved.
///
/// Times are minutes after midnight, so 15:00 is 15 * 60.
library;

import 'dart:math';

import 'scheduler.dart';

/// Something that repeats, such as college, a meal or sleep.
class FixedSlot {
  const FixedSlot(this.title, this.start, this.end,
      {this.weekdays = const {1, 2, 3, 4, 5, 6, 7}});

  final String title;
  final int start;

  /// If this is not after [start], the slot runs past midnight.
  final int end;

  /// The days it starts on, 1 (Monday) to 7 (Sunday).
  final Set<int> weekdays;
}

/// A habit that wants the same time on each of its days.
class PlannedHabit {
  const PlannedHabit(this.id, this.title, this.minutes, this.preferredStart,
      {this.weekdays = const {1, 2, 3, 4, 5, 6, 7},
      this.from,
      this.until,
      this.doneDays = const {}});

  final String id;
  final String title;
  final int minutes;
  final int preferredStart;

  /// The first and last day the habit runs. null means no limit.
  final DateTime? from;
  final DateTime? until;

  /// Days already ticked, which need no time.
  final Set<DateTime> doneDays;

  /// The days it is due, 1 (Monday) to 7 (Sunday).
  final Set<int> weekdays;

  bool dueOn(DateTime day) =>
      weekdays.contains(day.weekday) &&
      !doneDays.contains(day) &&
      (from == null || !day.isBefore(from!)) &&
      (until == null || !day.isAfter(until!));
}

typedef Gap = ({int start, int end});

class TimedSession {
  const TimedSession(
      this.taskId, this.title, this.day, this.start, this.minutes,
      {this.isHabit = false, this.moved = false});

  final String taskId;
  final String title;
  final DateTime day;
  final int start;
  final int minutes;

  /// If true, [taskId] is the habit's id.
  final bool isHabit;

  /// A habit that could not have its preferred time.
  final bool moved;
}

class DayPlan {
  const DayPlan(this.sessions, this.warnings, [this.skippedHabits = const []]);

  /// Habits that had no room at all on one of their days.
  final List<({String habitId, DateTime day})> skippedHabits;

  /// Sessions after the first day are the work that had to be shifted.
  final List<TimedSession> sessions;
  final List<PlanWarning> warnings;
}

const breakMinutes = 10;

/// The free gaps on [weekday] between [from] and [to].
List<Gap> freeGaps(List<FixedSlot> slots, int weekday,
    {int from = 0, int to = 24 * 60}) {
  final yesterday = weekday == 1 ? 7 : weekday - 1;
  final busy = <Gap>[];
  for (final s in slots) {
    final overnight = s.end <= s.start;
    if (s.weekdays.contains(weekday)) {
      busy.add((start: s.start, end: overnight ? 24 * 60 : s.end));
    }
    if (overnight && s.weekdays.contains(yesterday)) {
      busy.add((start: 0, end: s.end));
    }
  }
  busy.sort((a, b) => a.start.compareTo(b.start));

  final gaps = <Gap>[];
  var cursor = from;
  for (final b in busy) {
    final end = min(b.start, to);
    if (end > cursor) gaps.add((start: cursor, end: end));
    cursor = max(cursor, b.end);
  }
  if (to > cursor) gaps.add((start: cursor, end: to));
  return gaps;
}

/// The start closest to [preferred] where [minutes] fit, or null.
int? _nearestStart(List<Gap> gaps, int minutes, int preferred) {
  int? best;
  for (final g in gaps) {
    if (g.end - g.start < minutes) continue;
    final start = preferred.clamp(g.start, g.end - minutes);
    if (best == null || (start - preferred).abs() < (best - preferred).abs()) {
      best = start;
    }
  }
  return best;
}

/// Removes a booked time, and a break on each side, from the gaps.
List<Gap> _without(List<Gap> gaps, int start, int end) => [
      for (final g in gaps) ...[
        if (min(g.end, start - breakMinutes) > g.start)
          (start: g.start, end: min(g.end, start - breakMinutes)),
        if (g.end > max(g.start, end + breakMinutes))
          (start: max(g.start, end + breakMinutes), end: g.end),
      ],
    ];

/// Plans from [date]. Habits get their time first, then tasks. What does not fit moves to the following days, highest
/// priority first. Habits are placed on [date] and on each later day that
/// work is moved to. [restDays] apply to tasks only. [fromMinute] is the earliest time on the first day.
DayPlan planDays(
  List<ScheduleTask> tasks,
  List<FixedSlot> slots, {
  required DateTime date,
  int fromMinute = 0,
  int dayStart = 6 * 60,
  int dayEnd = 23 * 60,
  int maxDays = 7,
  Set<int> restDays = const {},
  List<PlannedHabit> habits = const [],
  List<TimedSession> booked = const [],
}) {
  final first = DateTime(date.year, date.month, date.day);
  final ordered = [...tasks]..sort((a, b) {
      final byPriority = b.priority.compareTo(a.priority);
      if (byPriority != 0) return byPriority;
      final never = DateTime(9999);
      return (a.deadline ?? never).compareTo(b.deadline ?? never);
    });
  final remaining = {for (final t in ordered) t.id: t.minutes};
  final sessions = <TimedSession>[];
  final skipped = <({String habitId, DateTime day})>[];
  final byTime = [...habits]
    ..sort((a, b) => a.preferredStart.compareTo(b.preferredStart));

  for (var i = 0; i < maxDays; i++) {
    final day = DateTime(first.year, first.month, first.day + i);
    if (i > 0 && remaining.values.every((minutes) => minutes == 0)) break;

    var gaps = freeGaps(
      slots,
      day.weekday,
      from: i == 0 ? max(dayStart, fromMinute) : dayStart,
      to: dayEnd,
    );
    // The same limit as the deadline scheduler, to leave room to rest.
    var budget =
        gaps.fold(0, (sum, g) => sum + g.end - g.start) * fillPercent ~/ 100;

    // Work that was already approved for this day keeps its time.
    for (final b in booked.where((b) => b.day == day)) {
      gaps = _without(gaps, b.start, b.start + b.minutes);
      budget -= b.minutes;
    }

    for (final habit in byTime) {
      if (!habit.dueOn(day)) continue;
      final start = _nearestStart(gaps, habit.minutes, habit.preferredStart);
      if (start == null) {
        skipped.add((habitId: habit.id, day: day));
        continue;
      }
      sessions.add(TimedSession(
        habit.id,
        habit.title,
        day,
        start,
        habit.minutes,
        isHabit: true,
        moved: start != habit.preferredStart,
      ));
      gaps = _without(gaps, start, start + habit.minutes);
      budget -= habit.minutes;
    }

    if (restDays.contains(day.weekday)) continue;

    var g = 0;
    var cursor = gaps.isEmpty ? 0 : gaps.first.start;

    for (final task in ordered) {
      final deadline = task.deadline;
      if (deadline != null && day.isAfter(deadline)) continue;

      while (remaining[task.id]! > 0 && g < gaps.length) {
        final left = remaining[task.id]!;
        final needed = min(minSession, left);
        if (budget < needed) break;
        if (gaps[g].end - cursor < needed) {
          g++;
          if (g < gaps.length) cursor = gaps[g].start;
          continue;
        }

        final length =
            [maxSession, left, budget, gaps[g].end - cursor].reduce(min);
        sessions
            .add(TimedSession(task.id, task.title, day, cursor, length));
        remaining[task.id] = left - length;
        budget -= length;
        cursor += length + breakMinutes;
      }
    }
  }

  sessions.sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    return byDay != 0 ? byDay : a.start.compareTo(b.start);
  });

  return DayPlan(sessions, [
    for (final t in ordered)
      if (remaining[t.id]! > 0)
        PlanWarning(
          t.id,
          t.title,
          remaining[t.id]!,
          pastDeadline: t.deadline != null && t.deadline!.isBefore(first),
        ),
  ], skipped);
}
