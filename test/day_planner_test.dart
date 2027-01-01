import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/scheduler/day_planner.dart';
import 'package:planner/features/scheduler/scheduler.dart';

void main() {
  final monday = DateTime(2027, 1, 4);
  final tuesday = DateTime(2027, 1, 5);
  const slots = [
    FixedSlot('College', 6 * 60, 15 * 60),
    FixedSlot('Dinner', 20 * 60, 21 * 60),
  ];

  ScheduleTask task(String id, int minutes,
          {int priority = 1, DateTime? deadline}) =>
      ScheduleTask(
        id: id,
        title: id,
        minutes: minutes,
        priority: priority,
        deadline: deadline,
      );

  test('work starts after college', () {
    final plan = planDays([task('a', 60)], slots, date: monday);

    expect(plan.sessions.single.start, 15 * 60);
  });

  test('sleep past midnight is blocked on both sides', () {
    final gaps = freeGaps(
        const [FixedSlot('Sleep', 23 * 60, 6 * 60)], DateTime.monday);

    expect(gaps, [(start: 6 * 60, end: 23 * 60)]);
  });

  test('overflow moves partly to the next day, high priority first', () {
    final plan = planDays(
      [task('low', 60), task('high', 60, priority: 3)],
      slots,
      date: monday,
      fromMinute: 21 * 60,
    );

    expect(
      plan.sessions.map((s) => (s.taskId, s.day, s.start, s.minutes)),
      [
        ('high', monday, 21 * 60, 60),
        ('low', monday, 22 * 60 + 10, 18),
        ('low', tuesday, 15 * 60, 42),
      ],
    );
    expect(plan.warnings, isEmpty);
  });

  test('work is not moved past its deadline', () {
    final plan = planDays(
      [task('a', 120, deadline: monday)],
      slots,
      date: monday,
      fromMinute: 22 * 60,
    );

    expect(plan.sessions.single.minutes, 39);
    expect(plan.warnings.single.unplannedMinutes, 81);
  });
}
