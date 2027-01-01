/// Proposes when to work on tasks. It only calculates; nothing is saved.
library;

import 'dart:math';

/// An unfinished task that needs time.
class ScheduleTask {
  const ScheduleTask({
    required this.id,
    required this.title,
    required this.minutes,
    this.deadline,
    this.priority = 1,
  });

  final String id;
  final String title;
  final int minutes;

  /// The last day it can be worked on.
  final DateTime? deadline;

  /// 1 is low, 2 is medium, 3 is high.
  final int priority;
}

/// One block of work on one day.
class Session {
  const Session(this.taskId, this.title, this.day, this.minutes);

  final String taskId;
  final String title;
  final DateTime day;
  final int minutes;
}

/// A task that could not be fully planned.
class PlanWarning {
  const PlanWarning(
    this.taskId,
    this.title,
    this.unplannedMinutes, {
    this.pastDeadline = false,
  });

  final String taskId;
  final String title;
  final int unplannedMinutes;
  final bool pastDeadline;
}

class Plan {
  const Plan(this.sessions, this.warnings);

  final List<Session> sessions;
  final List<PlanWarning> warnings;
}

const maxSession = 60;
const minSession = 15;

/// Only this share of free time is filled, which leaves room for breaks.
const fillPercent = 65;

/// Tasks without a deadline are spread over this many days.
const daysWithoutDeadline = 14;

/// [restDays] uses DateTime.monday to DateTime.sunday.
/// [busy] is the minutes already planned on each day.
Plan makePlan(
  List<ScheduleTask> tasks, {
  required DateTime today,
  required int freeMinutesPerDay,
  Set<int> restDays = const {},
  Map<DateTime, int> busy = const {},
}) {
  final start = DateTime(today.year, today.month, today.day);
  final capacity = freeMinutesPerDay * fillPercent ~/ 100;
  final load = {...busy};
  final sessions = <Session>[];
  final warnings = <PlanWarning>[];

  // Earliest deadline first, then highest priority. No deadline goes last.
  final noDeadline = DateTime(9999);
  final ordered = [...tasks]..sort((a, b) {
      final byDate =
          (a.deadline ?? noDeadline).compareTo(b.deadline ?? noDeadline);
      return byDate != 0 ? byDate : b.priority.compareTo(a.priority);
    });

  for (final task in ordered) {
    final deadline = task.deadline;
    if (deadline != null && deadline.isBefore(start)) {
      warnings.add(PlanWarning(task.id, task.title, task.minutes,
          pastDeadline: true));
      continue;
    }

    final days = <DateTime>[];
    for (var i = 0;; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      if (deadline == null ? i >= daysWithoutDeadline : day.isAfter(deadline)) {
        break;
      }
      if (!restDays.contains(day.weekday)) days.add(day);
    }

    var remaining = task.minutes;
    while (remaining > 0) {
      // The least busy day that still has room. Ties go to the earlier day.
      DateTime? best;
      for (final day in days) {
        final used = load[day] ?? 0;
        if (capacity - used < min(minSession, remaining)) continue;
        if (best == null || used < (load[best] ?? 0)) best = day;
      }
      if (best == null) break;

      final used = load[best] ?? 0;
      final length = min(min(maxSession, remaining), capacity - used);
      sessions.add(Session(task.id, task.title, best, length));
      load[best] = used + length;
      remaining -= length;
    }

    if (remaining > 0) {
      warnings.add(PlanWarning(task.id, task.title, remaining));
    }
  }

  sessions.sort((a, b) => a.day.compareTo(b.day));
  return Plan(sessions, warnings);
}
