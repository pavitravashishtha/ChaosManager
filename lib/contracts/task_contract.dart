class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.done,
    this.date,
    this.habitId,
  });

  final String id;
  final String title;
  final bool done;
  final DateTime? date;
  final String? habitId;
}

abstract class TaskContract {
  Stream<List<TaskItem>> watchDay(DateTime day);
  Stream<List<TaskItem>> watchForHabit(String habitId);
  Future<void> add(String title, {DateTime? date, String? habitId});
  Future<void> setDone(String taskId, bool done);
}
