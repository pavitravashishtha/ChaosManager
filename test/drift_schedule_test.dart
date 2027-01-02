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

  test('a habit time is saved and done days are read', () async {
    final gym = await db.into(db.habits).insertReturning(
          HabitsCompanion.insert(name: 'Gym', startDate: today),
        );
    await db.into(db.tasks).insert(TasksCompanion.insert(
          title: 'Gym',
          habitId: Value(gym.id),
          scheduledDate: Value(today),
          done: const Value(true),
        ));

    await schedule.setHabitTime(gym.id, 17 * 60, 45);

    final habit = (await schedule.loadHabits(today)).single;
    expect(habit.start, 1020);
    expect(habit.minutes, 45);
    expect(habit.weekdays, {1, 2, 3, 4, 5, 6, 7});
    expect(habit.doneDays, {today});
  });

  test('archived habits are left out', () async {
    await db.into(db.habits).insert(HabitsCompanion.insert(
          name: 'Old',
          startDate: DateTime(2026, 12, 1),
          endDate: Value(today),
        ));

    expect(await schedule.loadHabits(today), isEmpty);
  });

  test('a missed session is planned again and replaced on approval', () async {
    final essay = await db.into(db.tasks).insertReturning(
          TasksCompanion.insert(
            title: 'Essay',
            estimateMinutes: const Value(60),
          ),
        );
    final yesterday = DateTime(2027, 1, 3);
    await schedule.save([Session(essay.id, 'Essay', yesterday, 60)]);

    final input = await schedule.load(today);
    expect(input.tasks.single.minutes, 60);
    expect(input.missed, {essay.id: 60});

    // Loading alone changes nothing.
    final live = db.select(db.tasks)..where((t) => t.deleted.equals(false));
    expect(await live.get(), hasLength(2));

    await schedule.save([Session(essay.id, 'Essay', today, 60)], today: today);

    final sessions = (await live.get()).where((t) => t.parentId == essay.id);
    expect(sessions.single.scheduledDate, today);
  });

  test('a session is missed once its time today has passed', () async {
    final essay = await db.into(db.tasks).insertReturning(
          TasksCompanion.insert(
            title: 'Essay',
            estimateMinutes: const Value(60),
          ),
        );
    await schedule.saveTimed([TimedSession(essay.id, 'Essay', today, 900, 60)]);

    expect((await schedule.load(today, nowMinute: 930)).tasks, isEmpty);
    final later = await schedule.load(today, nowMinute: 960);
    expect(later.tasks.single.minutes, 60);
    expect(later.booked, isEmpty);
  });
}
