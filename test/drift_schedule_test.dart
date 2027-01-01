import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/features/scheduler/drift_schedule.dart';
import 'package:planner/features/scheduler/scheduler.dart';

void main() {
  late AppDatabase db;
  late DriftSchedule schedule;
  final today = DateTime(2027, 1, 4);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    schedule = DriftSchedule(db);
  });

  tearDown(() => db.close());

  test('an approved task is not planned again', () async {
    final essay = await db.into(db.tasks).insertReturning(
          TasksCompanion.insert(
            title: 'Essay',
            estimateMinutes: const Value(60),
          ),
        );
    await db.into(db.tasks).insert(TasksCompanion.insert(title: 'No estimate'));

    final before = await schedule.load(today);
    expect(before.tasks.single.id, essay.id);
    expect(before.withoutEstimate, 1);

    await schedule.save([Session(essay.id, 'Essay', today, 60)]);

    final after = await schedule.load(today);
    expect(after.tasks, isEmpty);
    expect(after.busy, {today: 60});
    final saved = (await db.select(db.tasks).get())
        .singleWhere((t) => t.parentId == essay.id);
    expect(saved.scheduledDate, today);
    expect(saved.estimateMinutes, 60);
  });
}
