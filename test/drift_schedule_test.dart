import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/features/scheduler/day_planner.dart';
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

  test('fixed slots are saved and removed', () async {
    await schedule.addSlot(
        const FixedSlot('College', 360, 900, weekdays: {1, 2, 3}));

    final slot = (await schedule.loadSlots()).single;
    expect(slot.weekdays, {1, 2, 3});
    expect(slot.end, 900);

    await schedule.removeSlot(slot);
    expect(await schedule.loadSlots(), isEmpty);
  });

  test('a timed plan keeps its time and leaves the rest to plan', () async {
    final essay = await db.into(db.tasks).insertReturning(
          TasksCompanion.insert(
            title: 'Essay',
            estimateMinutes: const Value(90),
          ),
        );

    await schedule.saveTimed([
      TimedSession(essay.id, 'Essay', today, 900, 60),
      TimedSession('gym', 'Gym', today, 1020, 60, isHabit: true),
    ]);

    final input = await schedule.load(today);
    expect(input.tasks.single.minutes, 30);
    expect(input.booked.single.start, 900);
    expect(await db.select(db.tasks).get(), hasLength(2));
  });
}
