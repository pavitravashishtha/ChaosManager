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

typedef Gap = ({int start, int end});

class TimedSession {
  const TimedSession(
      this.taskId, this.title, this.day, this.start, this.minutes);

  final String taskId;
  final String title;
  final DateTime day;
  final int start;
  final int minutes;
}

class DayPlan {
  const DayPlan(this.sessions, this.warnings);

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

/// Plans from [date]. What does not fit moves to the following days, highest
/// priority first. [fromMinute] is the earliest time on the first day.
DayPlan planDays(
  List<ScheduleTask> tasks,
  List<FixedSlot> slots, {
  required DateTime date,
  int fromMinute = 0,
  int dayStart = 6 * 60,
  int dayEnd = 23 * 60,
  int maxDays = 7,
  Set<int> restDays = const {},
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

  for (var i = 0; i < maxDays; i++) {
    final day = DateTime(first.year, first.month, first.day + i);
    if (restDays.contains(day.weekday)) continue;

    final gaps = freeGaps(
      slots,
      day.weekday,
      from: i == 0 ? max(dayStart, fromMinute) : dayStart,
      to: dayEnd,
    );
    if (gaps.isEmpty) continue;

    // The same limit as the deadline scheduler, to leave room to rest.
    var budget =
        gaps.fold(0, (sum, g) => sum + g.end - g.start) * fillPercent ~/ 100;
    var g = 0;
    var cursor = gaps.first.start;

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

  return DayPlan(sessions, [
    for (final t in ordered)
      if (remaining[t.id]! > 0)
        PlanWarning(
          t.id,
          t.title,
          remaining[t.id]!,
          pastDeadline: t.deadline != null && t.deadline!.isBefore(first),
        ),
  ]);
}
