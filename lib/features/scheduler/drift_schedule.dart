import 'package:drift/drift.dart';

import '../../data/database.dart';
import 'day_planner.dart';
import 'scheduler.dart';

typedef ScheduleInput = ({
  List<ScheduleTask> tasks,
  Map<DateTime, int> busy,
  int withoutEstimate,
  List<TimedSession> booked,
});

/// One of the person's habits. [minutes] and [start] are null until set.
typedef ScheduleHabit = ({
  String id,
  String name,
  int? minutes,
  int? start,
  Set<int> weekdays,
  DateTime from,
  DateTime? until,
  Set<DateTime> doneDays,
});

/// Reads what the scheduler needs and saves an approved plan.
///
/// Each session is saved as a dated subtask of its task.
class DriftSchedule {
  DriftSchedule(this._db);

  final AppDatabase _db;

  Future<ScheduleInput> load(DateTime today) async {
    final rows = await (_db.select(_db.tasks)
          ..where((t) => t.deleted.equals(false)))
        .get();
    final sessions = rows
        .where((t) => t.parentId != null && t.scheduledDate != null)
        .toList();
    // Sessions keep their time. Only the minutes not yet in a session are left.
    final planned = <String, int>{};
    for (final s in sessions) {
      planned[s.parentId!] =
          (planned[s.parentId!] ?? 0) + (s.estimateMinutes ?? 0);
    }
    int left(Task t) => t.estimateMinutes! - (planned[t.id] ?? 0);

    final busy = <DateTime, int>{};
    for (final s in sessions) {
      final day = s.scheduledDate!;
      if (s.done || day.isBefore(today)) continue;
      busy[day] = (busy[day] ?? 0) + (s.estimateMinutes ?? 0);
    }

    final open = rows.where((t) =>
        !t.done &&
        t.parentId == null &&
        t.habitId == null &&
        t.goalPeriod == 'day');

    return (
      tasks: [
        for (final t in open)
          if (t.estimateMinutes != null && left(t) > 0)
            ScheduleTask(
              id: t.id,
              title: t.title,
              minutes: left(t),
              deadline: t.deadline,
              priority: t.priority,
            ),
      ],
      busy: busy,
      withoutEstimate: open.where((t) => t.estimateMinutes == null).length,
      booked: [
        for (final s in sessions)
          if (s.startMinute != null && !s.done)
            TimedSession(s.parentId!, s.title, s.scheduledDate!,
                s.startMinute!, s.estimateMinutes ?? 0),
      ],
    );
  }

  /// Call this only after the user approves the plan.
  Future<void> save(List<Session> sessions) => _db.transaction(() async {
        for (final s in sessions) {
          await _db.into(_db.tasks).insert(TasksCompanion.insert(
                title: s.title,
                parentId: Value(s.taskId),
                scheduledDate: Value(s.day),
                estimateMinutes: Value(s.minutes),
              ));
        }
      });

  /// Saves an approved timed plan. Habits have their own tasks, so their
  /// sessions are not saved.
  Future<void> saveTimed(List<TimedSession> sessions) =>
      _db.transaction(() async {
        for (final s in sessions.where((s) => !s.isHabit)) {
          await _db.into(_db.tasks).insert(TasksCompanion.insert(
                title: s.title,
                parentId: Value(s.taskId),
                scheduledDate: Value(s.day),
                startMinute: Value(s.start),
                estimateMinutes: Value(s.minutes),
              ));
        }
      });

  /// Habits that are not deleted or archived.
  Future<List<ScheduleHabit>> loadHabits(DateTime today) async {
    final habits = await (_db.select(_db.habits)
          ..where((h) =>
              h.deleted.equals(false) &
              (h.endDate.isNull() | h.endDate.isBiggerThanValue(today)))
          ..orderBy([(h) => OrderingTerm(expression: h.name)]))
        .get();
    final done = await (_db.select(_db.tasks)
          ..where((t) =>
              t.deleted.equals(false) &
              t.done.equals(true) &
              t.habitId.isNotNull()))
        .get();
    DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

    return [
      for (final h in habits)
        (
          id: h.id,
          name: h.name,
          minutes: h.targetMinutes,
          start: h.startMinute,
          // Stored as digits, "1" for Monday to "7" for Sunday.
          weekdays: {
            for (var d = 1; d <= 7; d++)
              if (h.weekdays.contains('$d')) d,
          },
          from: dayOnly(h.startDate),
          until: h.endDate == null ? null : dayOnly(h.endDate!),
          doneDays: {
            for (final t in done)
              if (t.habitId == h.id && t.scheduledDate != null)
                t.scheduledDate!,
          },
        ),
    ];
  }

  /// Saves the preferred start time and duration on the habit itself.
  Future<void> setHabitTime(String habitId, int start, int minutes) async {
    final query = _db.update(_db.habits)..where((h) => h.id.equals(habitId));
    await query.write(HabitsCompanion(
      startMinute: Value(start),
      targetMinutes: Value(minutes),
      updatedAt: Value(DateTime.now().toUtc()),
    ));
  }

  /// The table has one row for each day. Rows with the same name and times
  /// are shown as one slot.
  Future<List<FixedSlot>> loadSlots() async {
    final rows = await (_db.select(_db.fixedSlots)
          ..where((s) => s.deleted.equals(false)))
        .get();
    final days = <(String, int, int), Set<int>>{};
    for (final r in rows) {
      days
          .putIfAbsent((r.title, r.startMinute, r.endMinute), () => {})
          .add(r.weekday);
    }

    return [
      for (final e in days.entries)
        FixedSlot(e.key.$1, e.key.$2, e.key.$3, weekdays: e.value),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  Future<void> addSlot(FixedSlot slot) => _db.transaction(() async {
        for (final day in slot.weekdays) {
          await _db.into(_db.fixedSlots).insert(FixedSlotsCompanion.insert(
                title: slot.title,
                weekday: day,
                startMinute: slot.start,
                endMinute: slot.end,
              ));
        }
      });

  Future<void> removeSlot(FixedSlot slot) async {
    final query = _db.update(_db.fixedSlots)
      ..where((s) =>
          s.title.equals(slot.title) &
          s.startMinute.equals(slot.start) &
          s.endMinute.equals(slot.end) &
          s.deleted.equals(false));
    await query.write(FixedSlotsCompanion(
      deleted: const Value(true),
      updatedAt: Value(DateTime.now().toUtc()),
    ));
  }
}
