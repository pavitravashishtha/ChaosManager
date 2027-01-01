import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/features/tasks/drift_tasks.dart';

void main() {
  late AppDatabase db;
  late DriftTasks tasks;
  final day = DateTime(2027, 1, 5);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = DriftTasks(db);
  });

  tearDown(() => db.close());

  test('an added task appears on its day only', () async {
    await tasks.add('Study', date: DateTime(2027, 1, 5, 18, 30));

    final items = await tasks.watchDay(day).first;
    expect(items.single.title, 'Study');
    expect(items.single.date, day);
    expect(items.single.done, false);
    expect(await tasks.watchDay(DateTime(2027, 1, 6)).first, isEmpty);
  });

  test('the full list includes tasks with and without a date', () async {
    await tasks.add('Study', date: day);
    await tasks.add('Buy milk');

    final items = await tasks.watchAll().first;
    expect(items.map((t) => t.title), ['Buy milk', 'Study']);
  });

  test('a task can be ticked and unticked', () async {
    await tasks.add('Study', date: day);
    final id = (await tasks.watchDay(day).first).single.id;

    await tasks.setDone(id, true);
    expect((await tasks.watchDay(day).first).single.done, true);

    await tasks.setDone(id, false);
    expect((await tasks.watchDay(day).first).single.done, false);
  });

  test('a date can be set and removed', () async {
    await tasks.add('Study');
    final id = (await tasks.watchAll().first).single.id;

    await tasks.setDate(id, DateTime(2027, 1, 5, 14));
    expect((await tasks.watchDay(day).first).single.date, day);

    await tasks.setDate(id, null);
    expect(await tasks.watchDay(day).first, isEmpty);
    expect((await tasks.watchAll().first).single.date, null);
  });

  test('goals are saved at the start of their week or month', () async {
    await tasks.addGoal('Read a book', 'month', day);
    await tasks.addGoal('Gym', 'week', day); // 5 January 2027 is a Tuesday.

    final items = (await tasks.watchAll().first).cast<TaskEntry>();

    expect(items.map((t) => t.title), ['Gym', 'Read a book']);
    expect(items.map((t) => t.goalPeriod), ['week', 'month']);
    expect(items.first.date, DateTime(2027, 1, 4));
    expect(items.last.date, DateTime(2027, 1, 1));
  });

  test('goals are not listed as tasks for a day', () async {
    await tasks.addGoal('Gym', 'week', day);

    expect(await tasks.watchDay(DateTime(2027, 1, 4)).first, isEmpty);
  });

  test('deleting a task also deletes its subtasks', () async {
    await tasks.add('Project');
    await tasks.add('Other');
    final id = (await tasks.watchAll().first)
        .singleWhere((t) => t.title == 'Project')
        .id;
    await tasks.addSubtask(id, 'Part 1');

    final all = (await tasks.watchAll().first).cast<TaskEntry>();
    expect(all.singleWhere((t) => t.title == 'Part 1').parentId, id);

    await tasks.delete(id);

    expect((await tasks.watchAll().first).single.title, 'Other');
  });

  test('task details can be saved and cleared', () async {
    await tasks.add('Essay');
    Future<TaskEntry> read() async =>
        (await tasks.watchAll().first).single as TaskEntry;
    final id = (await read()).id;

    await tasks.setDetails(id,
        deadline: DateTime(2027, 1, 9, 17),
        estimateMinutes: 90,
        priority: 3);
    var task = await read();
    expect(task.deadline, DateTime(2027, 1, 9));
    expect(task.estimateMinutes, 90);
    expect(task.priority, 3);

    await tasks.setDetails(id,
        deadline: null, estimateMinutes: null, priority: 1);
    task = await read();
    expect(task.deadline, null);
    expect(task.estimateMinutes, null);
  });

  test('a task can be renamed', () async {
    await tasks.add('Stdy');
    final id = (await tasks.watchAll().first).single.id;

    await tasks.rename(id, 'Study');

    expect((await tasks.watchAll().first).single.title, 'Study');
  });

  test('deleting hides a task but keeps its row', () async {
    await tasks.add('Study');
    final id = (await tasks.watchAll().first).single.id;

    await tasks.delete(id);

    expect(await tasks.watchAll().first, isEmpty);
    expect((await db.select(db.tasks).get()).single.deleted, true);
  });

  test('a habit gets one task per day', () async {
    await tasks.add('Run', date: day, habitId: 'h1');
    await tasks.add('Run', date: DateTime(2027, 1, 5, 9), habitId: 'h1');
    await tasks.add('Run', date: DateTime(2027, 1, 6), habitId: 'h1');

    expect(await tasks.watchForHabit('h1').first, hasLength(2));
  });

  test('a deleted habit task is hidden and not created again', () async {
    await tasks.add('Run', date: day, habitId: 'h1');
    await db.update(db.tasks).write(const TasksCompanion(deleted: Value(true)));

    await tasks.add('Run', date: day, habitId: 'h1');

    expect(await tasks.watchDay(day).first, isEmpty);
    expect(await db.select(db.tasks).get(), hasLength(1));
  });
}
