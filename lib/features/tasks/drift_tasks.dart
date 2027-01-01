import 'package:drift/drift.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';

/// A task with its goal period: 'day' (an ordinary task), 'week' or 'month'.
class TaskEntry extends TaskItem {
  const TaskEntry({
    required super.id,
    required super.title,
    required super.done,
    super.date,
    super.habitId,
    required this.goalPeriod,
    this.parentId,
    this.deadline,
    this.estimateMinutes,
    this.priority = 1,
    this.startMinute,
  });

  final String goalPeriod;

  /// Set on a subtask: the id of the task it is part of.
  final String? parentId;

  final DateTime? deadline;
  final int? estimateMinutes;

  /// Minutes after midnight, for a scheduled session.
  final int? startMinute;

  /// 1 is low, 2 is medium, 3 is high.
  final int priority;
}

/// The real tasks, saved in the database.
class DriftTasks implements TaskContract {
  DriftTasks(this._db);

  final AppDatabase _db;

  /// Removes the time, so every task on a day has the same date.
  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Every task that isn't deleted. Used by the Tasks screen.
  Stream<List<TaskItem>> watchAll() => _watch((t) => const Constant(true));

  @override
  Stream<List<TaskItem>> watchDay(DateTime day) =>
      _watch(
        // Weekly and monthly goals are not tasks for one day.
        (t) =>
            t.scheduledDate.equals(_dayOnly(day)) &
            t.goalPeriod.equals('day'),
      );

  @override
  Stream<List<TaskItem>> watchForHabit(String habitId) =>
      _watch((t) => t.habitId.equals(habitId));

  Stream<List<TaskItem>> _watch(Expression<bool> Function($TasksTable) match) {
    final query = _db.select(_db.tasks)
      ..where((t) => t.deleted.equals(false))
      ..where(match)
      ..orderBy([
        (t) => OrderingTerm(expression: t.title),
        (t) => OrderingTerm(expression: t.id),
      ]);

    return query.watch().map((rows) => rows.map(_toItem).toList());
  }

  TaskItem _toItem(Task row) => TaskEntry(
        id: row.id,
        title: row.title,
        done: row.done,
        date: row.scheduledDate,
        habitId: row.habitId,
        goalPeriod: row.goalPeriod,
        parentId: row.parentId,
        deadline: row.deadline,
        estimateMinutes: row.estimateMinutes,
        priority: row.priority,
        startMinute: row.startMinute,
      );

  @override
  Future<void> add(String title, {DateTime? date, String? habitId}) {
    final day = date == null ? null : _dayOnly(date);

    // A transaction stops two calls from both adding the same habit task.
    return _db.transaction(() async {
      if (habitId != null) {
        // Deleted tasks count too, so a removed habit task stays removed.
        final query = _db.select(_db.tasks)
          ..where((t) => t.habitId.equals(habitId))
          ..where((t) => day == null
              ? t.scheduledDate.isNull()
              : t.scheduledDate.equals(day));
        if ((await query.get()).isNotEmpty) return;
      }

      await _db.into(_db.tasks).insert(TasksCompanion.insert(
            title: title,
            scheduledDate: Value(day),
            habitId: Value(habitId),
          ));
    });
  }

  /// The date a goal is saved under: the Monday of its week, or the 1st.
  static DateTime goalStart(String period, DateTime day) => period == 'week'
      ? DateTime(day.year, day.month, day.day - (day.weekday - 1))
      : DateTime(day.year, day.month);

  /// period is 'week' or 'month'.
  Future<void> addGoal(String title, String period, DateTime day) =>
      _db.into(_db.tasks).insert(TasksCompanion.insert(
            title: title,
            goalPeriod: Value(period),
            scheduledDate: Value(goalStart(period, day)),
          ));

  Future<void> addSubtask(String parentId, String title) => _db
      .into(_db.tasks)
      .insert(TasksCompanion.insert(title: title, parentId: Value(parentId)));

  @override
  Future<void> setDone(String taskId, bool done) =>
      _change(taskId, TasksCompanion(done: Value(done)));

  Future<void> rename(String taskId, String title) =>
      _change(taskId, TasksCompanion(title: Value(title)));

  /// Pass null to remove the date. Not for habit tasks.
  Future<void> setDate(String taskId, DateTime? date) => _change(
        taskId,
        TasksCompanion(
          scheduledDate: Value(date == null ? null : _dayOnly(date)),
        ),
      );

  /// Saves what the scheduler needs. null clears a deadline or estimate.
  Future<void> setDetails(
    String taskId, {
    required DateTime? deadline,
    required int? estimateMinutes,
    required int priority,
  }) =>
      _change(
        taskId,
        TasksCompanion(
          deadline: Value(deadline == null ? null : _dayOnly(deadline)),
          estimateMinutes: Value(estimateMinutes),
          priority: Value(priority),
        ),
      );

  /// Hides the task and its subtasks. The rows are kept, so sync can pass
  /// the deletion on.
  Future<void> delete(String taskId) => _db.transaction(() async {
        await _change(taskId, const TasksCompanion(deleted: Value(true)));

        final subtasks = _db.update(_db.tasks)
          ..where((t) => t.parentId.equals(taskId))
          ..where((t) => t.deleted.equals(false));
        await subtasks.write(TasksCompanion(
          deleted: const Value(true),
          updatedAt: Value(DateTime.now().toUtc()),
        ));
      });

  /// Every edit goes through here, so updatedAt is never forgotten.
  Future<void> _change(String taskId, TasksCompanion changes) async {
    final query = _db.update(_db.tasks)
      ..where((t) => t.id.equals(taskId))
      ..where((t) => t.deleted.equals(false));

    await query.write(
      changes.copyWith(updatedAt: Value(DateTime.now().toUtc())),
    );
  }
}
