import 'package:drift/drift.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';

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
      _watch((t) => t.scheduledDate.equals(_dayOnly(day)));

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

  TaskItem _toItem(Task row) => TaskItem(
        id: row.id,
        title: row.title,
        done: row.done,
        date: row.scheduledDate,
        habitId: row.habitId,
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

  /// Hides the task but keeps the row, so sync can pass the deletion on.
  Future<void> delete(String taskId) =>
      _change(taskId, const TasksCompanion(deleted: Value(true)));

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
