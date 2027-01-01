import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/scheduler/scheduler.dart';

void main() {
  final monday = DateTime(2027, 1, 4);
  final tuesday = DateTime(2027, 1, 5);
  final wednesday = DateTime(2027, 1, 6);

  ScheduleTask task(String id, int minutes,
          {DateTime? deadline, int priority = 1}) =>
      ScheduleTask(
        id: id,
        title: id,
        minutes: minutes,
        deadline: deadline,
        priority: priority,
      );

  test('work is spread over the least busy days', () {
    final plan = makePlan(
      [task('essay', 120, deadline: wednesday)],
      today: monday,
      freeMinutesPerDay: 200,
    );

    expect(plan.sessions.map((s) => s.day), [monday, tuesday]);
    expect(plan.sessions.map((s) => s.minutes), [60, 60]);
    expect(plan.warnings, isEmpty);
  });

  test('days that are already busy are used last', () {
    final plan = makePlan(
      [task('essay', 60, deadline: tuesday)],
      today: monday,
      freeMinutesPerDay: 200,
      busy: {monday: 60},
    );

    expect(plan.sessions.single.day, tuesday);
  });

  test('warns when the work does not fit', () {
    final plan = makePlan(
      [task('essay', 120, deadline: monday)],
      today: monday,
      freeMinutesPerDay: 100, // 65 can be filled.
    );

    expect(plan.sessions.single.minutes, 60);
    expect(plan.warnings.single.unplannedMinutes, 60);
    expect(plan.warnings.single.pastDeadline, false);
  });

  test('nothing is planned on rest days', () {
    final plan = makePlan(
      [task('essay', 180, deadline: wednesday)],
      today: monday,
      freeMinutesPerDay: 200,
      restDays: {DateTime.tuesday},
    );

    expect(plan.sessions.map((s) => s.day), [monday, monday, wednesday]);
    expect(plan.warnings, isEmpty);
  });

  test('a past deadline gives a warning and no sessions', () {
    final plan = makePlan(
      [task('essay', 60, deadline: DateTime(2027, 1, 3))],
      today: monday,
      freeMinutesPerDay: 200,
    );

    expect(plan.sessions, isEmpty);
    expect(plan.warnings.single.pastDeadline, true);
  });

  test('higher priority goes first when deadlines match', () {
    final plan = makePlan(
      [
        task('low', 60, deadline: monday),
        task('high', 60, deadline: monday, priority: 3),
      ],
      today: monday,
      freeMinutesPerDay: 100,
    );

    expect(plan.sessions.single.taskId, 'high');
    expect(plan.warnings.single.taskId, 'low');
  });
}
