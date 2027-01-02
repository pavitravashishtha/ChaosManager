import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/habits/streak_logic.dart';

void main() {
  group('calculateCurrentStreak', () {
    // 12:00 is safely past the default 8-hour grace window after midnight.
    final now = DateTime(2026, 12, 30, 12, 0);

    test('returns 0 for zero completions', () {
      expect(calculateCurrentStreak([], now: now), 0);
      expect(
        calculateCurrentStreak([], restDays: [now], now: now),
        0,
      );
    });

    test('counts a normal unbroken streak backward from now', () {
      final completions = [
        DateTime(2026, 12, 30, 11, 30),
        DateTime(2026, 12, 29, 9, 15),
        DateTime(2026, 12, 28, 7, 0),
        DateTime(2026, 12, 27, 22, 45),
      ];

      expect(calculateCurrentStreak(completions, now: now), 4);
    });

    test('works with default now (DateTime.now())', () {
      final current = DateTime.now();
      final yesterday = DateTime(current.year, current.month, current.day - 1);
      final twoDaysAgo = DateTime(current.year, current.month, current.day - 2);

      expect(calculateCurrentStreak([twoDaysAgo, current, yesterday]), 3);
    });

    test('deduplicates multiple completions on the same day', () {
      final completions = [
        DateTime(2026, 12, 30, 8, 0),
        DateTime(2026, 12, 30, 11, 0),
        DateTime(2026, 12, 29, 10, 0),
      ];

      expect(calculateCurrentStreak(completions, now: now), 2);
    });

    test('does not break the streak when a rest day is not completed', () {
      final completions = [
        DateTime(2026, 12, 30, 10, 0),
        // Dec 29 is a designated rest day (not completed)
        DateTime(2026, 12, 28, 10, 0),
        DateTime(2026, 12, 27, 10, 0),
      ];
      final restDays = [DateTime(2026, 12, 29, 10, 0)];

      expect(
        calculateCurrentStreak(completions, restDays: restDays, now: now),
        3,
      );
    });

    test('preserves streak when today itself is a rest day', () {
      final completions = [
        DateTime(2026, 12, 29, 10, 0),
        DateTime(2026, 12, 28, 10, 0),
      ];
      final restDays = [DateTime(2026, 12, 30, 10, 0)];

      expect(
        calculateCurrentStreak(completions, restDays: restDays, now: now),
        2,
      );
    });

    test('counts a completion made on a rest day', () {
      final completions = [
        DateTime(2026, 12, 30, 10, 0),
        DateTime(2026, 12, 29, 10, 0),
      ];
      final restDays = [DateTime(2026, 12, 29, 10, 0)];

      expect(
        calculateCurrentStreak(completions, restDays: restDays, now: now),
        2,
      );
    });

    test('breaks the streak on a missed day that is not a rest day', () {
      final completions = [
        DateTime(2026, 12, 30, 10, 0),
        // Dec 29 missed and NOT a rest day
        DateTime(2026, 12, 28, 10, 0),
        DateTime(2026, 12, 27, 10, 0),
      ];

      expect(calculateCurrentStreak(completions, now: now), 1);
    });

    test('returns 0 when today is missed after graceHours has passed', () {
      final completions = [
        DateTime(2026, 12, 29, 10, 0),
        DateTime(2026, 12, 28, 10, 0),
      ];

      expect(calculateCurrentStreak(completions, now: now), 0);
    });

    group('graceHours', () {
      final completions = [
        DateTime(2026, 12, 29, 18, 0),
        DateTime(2026, 12, 28, 18, 0),
      ];

      test('does not break streak while within graceHours after rollover', () {
        final justAfterMidnight = DateTime(2026, 12, 30, 0, 30);
        final justBeforeGraceEnds = DateTime(2026, 12, 30, 7, 59, 59);

        expect(
          calculateCurrentStreak(completions, now: justAfterMidnight),
          2,
        );
        expect(
          calculateCurrentStreak(completions, now: justBeforeGraceEnds),
          2,
        );
      });

      test('breaks streak once graceHours has elapsed', () {
        final exactBoundary = DateTime(2026, 12, 30, 8, 0);
        final afterGrace = DateTime(2026, 12, 30, 9, 0);

        expect(calculateCurrentStreak(completions, now: exactBoundary), 0);
        expect(calculateCurrentStreak(completions, now: afterGrace), 0);
      });

      test('counts a completion already made during the grace window', () {
        final earlyCompletions = [
          ...completions,
          DateTime(2026, 12, 30, 5, 30),
        ];

        expect(
          calculateCurrentStreak(
            earlyCompletions,
            now: DateTime(2026, 12, 30, 6, 0),
          ),
          3,
        );
      });

      test('graceHours = 0 breaks immediately after rollover', () {
        expect(
          calculateCurrentStreak(
            completions,
            now: DateTime(2026, 12, 30, 0, 1),
            graceHours: 0,
          ),
          0,
        );
      });
    });

    group('dayStartHour', () {
      test(
        'dayStartHour = 8 assigns a 2am completion to the previous habit-day',
        () {
          final completions = [
            DateTime(2026, 12, 28, 20, 0), // habit-day Dec 28
            DateTime(2026, 12, 30, 2, 0), // 2am -> habit-day Dec 29
          ];

          // Checked at 3am Dec 30: still in habit-day Dec 29 (past grace).
          expect(
            calculateCurrentStreak(
              completions,
              now: DateTime(2026, 12, 30, 3, 0),
              dayStartHour: 8,
            ),
            2,
          );

          // Checked at 5pm Dec 30 (habit-day Dec 30, past 8h grace):
          // the 2am completion belonged to Dec 29, not Dec 30, so Dec 30 is missed.
          expect(
            calculateCurrentStreak(
              completions,
              now: DateTime(2026, 12, 30, 17, 0),
              dayStartHour: 8,
            ),
            0,
          );
        },
      );

      test('dayStartHour = 8 composes correctly with graceHours', () {
        final completions = [
          DateTime(2026, 12, 28, 21, 0), // habit-day Dec 28
          DateTime(2026, 12, 30, 2, 0), // 2am -> habit-day Dec 29
        ];

        // Rollover into habit-day Dec 30 happened at Dec 30 08:00.
        // At 10:00 (2h into the 8h grace window), anchor falls back to Dec 29.
        expect(
          calculateCurrentStreak(
            completions,
            now: DateTime(2026, 12, 30, 10, 0),
            dayStartHour: 8,
            graceHours: 8,
          ),
          2,
        );

        // At 16:00 (8h after 08:00 rollover), grace window has ended -> broken.
        expect(
          calculateCurrentStreak(
            completions,
            now: DateTime(2026, 12, 30, 16, 0),
            dayStartHour: 8,
            graceHours: 8,
          ),
          0,
        );

        // Rest day also uses the same dayStartHour bucketing:
        // Dec 30 03:00 buckets to habit-day Dec 29.
        expect(
          calculateCurrentStreak(
            [DateTime(2026, 12, 28, 21, 0)],
            restDays: [DateTime(2026, 12, 30, 3, 0)],
            now: DateTime(2026, 12, 30, 10, 0),
            dayStartHour: 8,
            graceHours: 8,
          ),
          1,
        );
      });
    });

    test('validates dayStartHour and graceHours bounds', () {
      expect(
        () => calculateCurrentStreak([], now: now, dayStartHour: -1),
        throwsRangeError,
      );
      expect(
        () => calculateCurrentStreak([], now: now, dayStartHour: 24),
        throwsRangeError,
      );
      expect(
        () => calculateCurrentStreak([], now: now, graceHours: -1),
        throwsRangeError,
      );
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

  group('shouldCelebrate', () {
    test('returns true when crossing exactly at 7, 21, 50, or 100', () {
      expect(shouldCelebrate(6, 7), isTrue);
      expect(shouldCelebrate(20, 21), isTrue);
      expect(shouldCelebrate(49, 50), isTrue);
      expect(shouldCelebrate(99, 100), isTrue);
    });

    test('returns false when staying below or already past a threshold', () {
      expect(shouldCelebrate(0, 1), isFalse);
      expect(shouldCelebrate(5, 6), isFalse);
      expect(shouldCelebrate(7, 8), isFalse);
      expect(shouldCelebrate(21, 22), isFalse);
      expect(shouldCelebrate(50, 51), isFalse);
      expect(shouldCelebrate(100, 101), isFalse);
      expect(shouldCelebrate(7, 7), isFalse);
      expect(shouldCelebrate(8, 7), isFalse);
      expect(shouldCelebrate(7, 0), isFalse);
    });

    test('detects crossing even when jumping over a threshold', () {
      expect(shouldCelebrate(6, 8), isTrue);
      expect(shouldCelebrate(20, 25), isTrue);
      expect(shouldCelebrate(48, 52), isTrue);
      expect(shouldCelebrate(95, 105), isTrue);
    });
  });

  group('celebrationMessage', () {
    test('formats streak, level, and combined milestone messages with habit name',
        () {
      expect(
        celebrationMessage(
          habitName: 'Morning run',
          previousStreak: 6,
          newStreak: 7,
          previousCompletions: 6,
          newCompletions: 7,
        ),
        'Morning run: 7-day streak! 🔥 Level up — Level 2!',
      );
      expect(
        celebrationMessage(
          habitName: 'Morning run',
          previousStreak: 6,
          newStreak: 7,
          previousCompletions: 10,
          newCompletions: 11,
        ),
        'Morning run: 7-day streak! 🔥',
      );
      expect(
        celebrationMessage(
          habitName: 'Morning run',
          previousStreak: 1,
          newStreak: 2,
          previousCompletions: 20,
          newCompletions: 21,
        ),
        'Morning run: Level up — Level 3!',
      );
      expect(
        celebrationMessage(
          habitName: 'Morning run',
          previousStreak: 7,
          newStreak: 8,
          previousCompletions: 10,
          newCompletions: 11,
        ),
        isNull,
      );
    });
  });

  group('bestStreakEver', () {
    test('returns 0 for zero completions', () {
      expect(bestStreakEver([]), 0);
    });

    test('finds an earlier longer streak even when current streak is shorter',
        () {
      // 10-day streak two months ago (Oct 1–10), then a long break,
      // then a 3-day current streak (Dec 29–31).
      final completions = [
        for (var d = 1; d <= 10; d++) DateTime(2026, 10, d, 10, 0),
        DateTime(2026, 12, 29, 10, 0),
        DateTime(2026, 12, 30, 10, 0),
        DateTime(2026, 12, 31, 10, 0),
      ];
      final now = DateTime(2026, 12, 31, 12, 0);

      expect(calculateCurrentStreak(completions, now: now), 3);
      expect(bestStreakEver(completions, now: now), 10);
    });

    test('bridges across rest days and respects dayStartHour', () {
      final completions = [
        DateTime(2026, 12, 10, 20, 0), // habit-day Dec 10
        DateTime(2026, 12, 12, 2, 0), // 2am -> habit-day Dec 11
        // Dec 12 is a rest day
        DateTime(2026, 12, 13, 18, 0), // habit-day Dec 13
        DateTime(2026, 12, 14, 18, 0), // habit-day Dec 14
      ];
      final restDays = [DateTime(2026, 12, 12, 12, 0)];

      expect(
        bestStreakEver(
          completions,
          restDays: restDays,
          dayStartHour: 8,
          now: DateTime(2026, 12, 31, 12, 0),
        ),
        4,
      );
    });
  });

  group('completionRate', () {
    test('computes percentage over non-rest days in a mixed window', () {
      // 10-day window: Dec 22..31. Sat Dec 26 & Sun Dec 27 are rest days -> 8 eligible.
      // 6 eligible days completed -> 75.0%.
      final since = DateTime(2026, 12, 22);
      final now = DateTime(2026, 12, 31, 12, 0);
      final restDays = [DateTime(2026, 12, 26), DateTime(2026, 12, 27)];
      final completions = [
        DateTime(2026, 12, 20), // outside window (ignored)
        DateTime(2026, 12, 22),
        DateTime(2026, 12, 23),
        DateTime(2026, 12, 24),
        DateTime(2026, 12, 28),
        DateTime(2026, 12, 29),
        DateTime(2026, 12, 30),
      ];

      expect(
        completionRate(completions, restDays, since: since, now: now),
        closeTo(75.0, 0.001),
      );
    });

    test('returns null for all-rest or empty windows, 0.0 for missed days', () {
      final since = DateTime(2026, 12, 29);
      final now = DateTime(2026, 12, 31, 12, 0);
      final allDays = [
        DateTime(2026, 12, 29),
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 31),
      ];

      expect(completionRate([], [], since: since, now: now), 0.0);
      expect(completionRate(allDays, [], since: since, now: now), 100.0);
      expect(completionRate([], allDays, since: since, now: now), isNull);
      expect(
        completionRate(allDays, [], since: now, now: since),
        isNull,
      );
    });
  });
}
