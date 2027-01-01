import 'package:flutter_test/flutter_test.dart';
import 'package:planner/data/database.dart';
import 'package:planner/features/habits/habits_repository.dart';

Habit _habit(String id) => Habit(
      id: id,
      updatedAt: DateTime.utc(2026, 12, 1),
      deleted: false,
      name: 'Habit $id',
      weekdays: '1234567',
      startDate: DateTime(2026, 12, 1),
    );

void main() {
  final beforeMidnight = DateTime(2026, 12, 30, 23, 59);
  final afterMidnight = DateTime(2026, 12, 31, 0, 1);

  group('dayKeyFor', () {
    test('same habit, same calendar day -> same key', () {
      final habit = _habit('h1');
      expect(
        dayKeyFor(habit, DateTime(2026, 12, 30, 8)),
        dayKeyFor(habit, beforeMidnight),
      );
      expect(dayKeyFor(habit, beforeMidnight), 'h1|2026-12-30');
    });

    test('same habit across midnight -> different keys', () {
      final habit = _habit('h1');
      expect(
        dayKeyFor(habit, beforeMidnight),
        isNot(dayKeyFor(habit, afterMidnight)),
      );
      expect(dayKeyFor(habit, afterMidnight), 'h1|2026-12-31');
    });

    test('different habits on the same day -> different keys', () {
      expect(
        dayKeyFor(_habit('h1'), beforeMidnight),
        isNot(dayKeyFor(_habit('h2'), beforeMidnight)),
      );
    });
  });

  group('habitsNeedingEnsure', () {
    test('re-ensures a habit on the new day after midnight', () {
      final habit = _habit('h1');
      final ensured = <String>{};

      // Yesterday: needs ensuring, then gets recorded.
      expect(habitsNeedingEnsure([habit], ensured, beforeMidnight), [habit]);
      ensured.add(dayKeyFor(habit, beforeMidnight));

      // Later the same day: nothing to do.
      expect(habitsNeedingEnsure([habit], ensured, beforeMidnight), isEmpty);

      // After midnight: same habit needs ensuring again.
      expect(habitsNeedingEnsure([habit], ensured, afterMidnight), [habit]);
    });

    test('does not modify the ensured set', () {
      final ensured = <String>{};
      habitsNeedingEnsure([_habit('h1')], ensured, afterMidnight);
      expect(ensured, isEmpty);
    });
  });

  group('buildHabitHistory', () {
    test('caps at 90 days, oldest first', () {
      final habit = Habit(
        id: 'h1',
        updatedAt: DateTime.utc(2026, 1, 1),
        deleted: false,
        name: 'Old habit',
        weekdays: '1234567',
        startDate: DateTime(2026, 1, 1),
      );
      final history =
          buildHabitHistory(habit, const [], now: DateTime(2026, 12, 31, 12));
      expect(history.length, 90);
      expect(history.first.date, DateTime(2026, 10, 3));
      expect(history.last.date, DateTime(2026, 12, 31));
      expect(history.last.status, HabitDayStatus.pending);
      expect(history.first.status, HabitDayStatus.missed);
    });

    test('stops at endDate for archived habits', () {
      final habit = Habit(
        id: 'h1',
        updatedAt: DateTime.utc(2026, 12, 1),
        deleted: false,
        name: 'Archived',
        weekdays: '1234567',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 25),
      );
      final history = buildHabitHistory(
        habit,
        [DateTime(2026, 12, 25)],
        now: DateTime(2026, 12, 31),
      );
      expect(history.length, 6);
      expect(history.last.date, DateTime(2026, 12, 25));
      expect(history.last.status, HabitDayStatus.completed);
    });
  });

  group('hasCalendarDayChanged', () {
    test('false within a day, true across midnight', () {
      expect(
        hasCalendarDayChanged(DateTime(2026, 12, 30, 1), beforeMidnight),
        isFalse,
      );
      expect(hasCalendarDayChanged(beforeMidnight, afterMidnight), isTrue);
    });
  });
}
