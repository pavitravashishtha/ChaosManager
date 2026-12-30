import 'dart:async';

import 'task_contract.dart';

/// Temporary in-memory tasks, for use until the real version exists.
class FakeTasks implements TaskContract {
  final List<TaskItem> _items = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 0;

  DateTime? _dayOnly(DateTime? d) =>
      d == null ? null : DateTime(d.year, d.month, d.day);

  Stream<List<TaskItem>> _watch(bool Function(TaskItem) match) {
    return Stream.multi((listener) {
      listener.add(_items.where(match).toList());
      final sub = _changes.stream.listen(
        (_) => listener.add(_items.where(match).toList()),
      );
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<TaskItem>> watchDay(DateTime day) =>
      _watch((t) => t.date == _dayOnly(day));

  @override
  Stream<List<TaskItem>> watchForHabit(String habitId) =>
      _watch((t) => t.habitId == habitId);

  @override
  Future<void> add(String title, {DateTime? date, String? habitId}) async {
    final day = _dayOnly(date);
    final exists = habitId != null &&
        _items.any((t) => t.habitId == habitId && t.date == day);
    if (exists) return;
    _items.add(TaskItem(
      id: '${_nextId++}',
      title: title,
      done: false,
      date: day,
      habitId: habitId,
    ));
    _changes.add(null);
  }

  @override
  Future<void> setDone(String taskId, bool done) async {
    final i = _items.indexWhere((t) => t.id == taskId);
    if (i < 0) return;
    final old = _items[i];
    _items[i] = TaskItem(
      id: old.id,
      title: old.title,
      done: done,
      date: old.date,
      habitId: old.habitId,
    );
    _changes.add(null);
  }
}
