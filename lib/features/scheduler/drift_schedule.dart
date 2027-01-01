import 'package:drift/drift.dart';

import '../../data/database.dart';
import 'scheduler.dart';

typedef ScheduleInput = ({
  List<ScheduleTask> tasks,
  Map<DateTime, int> busy,
  int withoutEstimate,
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
    // A task with sessions keeps them. It is never planned a second time.
    final planned = {for (final s in sessions) s.parentId};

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
        t.goalPeriod == 'day' &&
        !planned.contains(t.id));

    return (
      tasks: [
        for (final t in open)
          if (t.estimateMinutes != null)
            ScheduleTask(
              id: t.id,
              title: t.title,
              minutes: t.estimateMinutes!,
              deadline: t.deadline,
              priority: t.priority,
            ),
      ],
      busy: busy,
      withoutEstimate: open.where((t) => t.estimateMinutes == null).length,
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
}
