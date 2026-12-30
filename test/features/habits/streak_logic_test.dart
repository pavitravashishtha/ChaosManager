import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/habits/streak_logic.dart';

void main() {
  group('calculateCurrentStreak', () {
    final today = DateTime(2026, 12, 30);

    test('returns 0 for zero completions', () {
      expect(calculateCurrentStreak([], today: today), 0);
      expect(
        calculateCurrentStreak([], restDays: [today], today: today),
        0,
      );
    });

    test('counts a normal unbroken streak backward from today', () {
      final completions = [
        DateTime(2026, 12, 30, 18, 30),
        DateTime(2026, 12, 29, 9, 15),
        DateTime(2026, 12, 28, 7, 0),
        DateTime(2026, 12, 27, 22, 45),
      ];

      expect(calculateCurrentStreak(completions, today: today), 4);
    });

    test('works with default today (DateTime.now())', () {
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final twoDaysAgo = DateTime(now.year, now.month, now.day - 2);

      expect(calculateCurrentStreak([twoDaysAgo, now, yesterday]), 3);
    });

    test('deduplicates multiple completions on the same day', () {
      final completions = [
        DateTime(2026, 12, 30, 8, 0),
        DateTime(2026, 12, 30, 21, 0),
        DateTime(2026, 12, 29, 10, 0),
      ];

      expect(calculateCurrentStreak(completions, today: today), 2);
    });

    test('does not break the streak when a rest day is not completed', () {
      final completions = [
        DateTime(2026, 12, 30),
        // Dec 29 is a designated rest day (not completed)
        DateTime(2026, 12, 28),
        DateTime(2026, 12, 27),
      ];
      final restDays = [DateTime(2026, 12, 29)];

      expect(
        calculateCurrentStreak(completions, restDays: restDays, today: today),
        3,
      );
    });

    test('preserves streak when today itself is a rest day', () {
      final completions = [
        DateTime(2026, 12, 29),
        DateTime(2026, 12, 28),
      ];
      final restDays = [DateTime(2026, 12, 30)];

      expect(
        calculateCurrentStreak(completions, restDays: restDays, today: today),
        2,
      );
    });

    test('counts a completion made on a rest day', () {
      final completions = [
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 29),
      ];
      final restDays = [DateTime(2026, 12, 29)];

      expect(
        calculateCurrentStreak(completions, restDays: restDays, today: today),
        2,
      );
    });

    test('breaks the streak on a missed day that is not a rest day', () {
      final completions = [
        DateTime(2026, 12, 30),
        // Dec 29 missed and NOT a rest day
        DateTime(2026, 12, 28),
        DateTime(2026, 12, 27),
      ];

      expect(calculateCurrentStreak(completions, today: today), 1);
    });

    test('returns 0 when today is missed and not a rest day', () {
      final completions = [
        DateTime(2026, 12, 29),
        DateTime(2026, 12, 28),
      ];

      expect(calculateCurrentStreak(completions, today: today), 0);
    });
  });

  group('calculateLevel', () {
    test('returns level 1 for zero completions and negative safety', () {
      expect(calculateLevel(0), 1);
      expect(calculateLevel(-1), 1);
    });

    test('matches exact thresholds and one below each threshold', () {
      expect(calculateLevel(6), 1);
      expect(calculateLevel(7), 2);

      expect(calculateLevel(20), 2);
      expect(calculateLevel(21), 3);

      expect(calculateLevel(49), 3);
      expect(calculateLevel(50), 4);

      expect(calculateLevel(99), 4);
      expect(calculateLevel(100), 5);
      expect(calculateLevel(250), 5);
    });
  });
}
