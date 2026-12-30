import 'package:chaos_manager/features/expenses/logic/budget_projection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('projectMonthEndSpendPaise', () {
    test('projects variable spend linearly and adds fixed spend unscaled', () {
      final projected = projectMonthEndSpendPaise(
        variableSpentPaise: 150000, // ₹1,500 over 15 days -> ₹3,000 for 30 days
        fixedSpentPaise: 1000000, // ₹10,000 rent (not multiplied)
        dayOfMonth: 15,
        daysInMonth: 30,
      );

      expect(projected, 1300000);
    });

    test('returns 0 when nothing has been spent yet', () {
      final projected = projectMonthEndSpendPaise(
        variableSpentPaise: 0,
        fixedSpentPaise: 0,
        dayOfMonth: 10,
        daysInMonth: 30,
      );

      expect(projected, 0);
    });

    test('guards divide-by-zero when dayOfMonth <= 0', () {
      expect(
        projectMonthEndSpendPaise(
          variableSpentPaise: 50000,
          fixedSpentPaise: 200000,
          dayOfMonth: 0,
          daysInMonth: 30,
        ),
        250000,
      );
      expect(
        projectMonthEndSpendPaise(
          variableSpentPaise: 50000,
          fixedSpentPaise: 200000,
          dayOfMonth: -2,
          daysInMonth: 30,
        ),
        250000,
      );
    });

    test('projects from day 1 without divide-by-zero', () {
      final projected = projectMonthEndSpendPaise(
        variableSpentPaise: 10000,
        fixedSpentPaise: 500000,
        dayOfMonth: 1,
        daysInMonth: 30,
      );

      expect(projected, 800000);
    });
  });

  group('computeDailySafeToSpend', () {
    test('computes mid-month daily allowance and days remaining', () {
      final result = computeDailySafeToSpend(
        budgetLimitPaise: 300000, // ₹3,000
        spentSoFarPaise: 140000, // ₹1,400 spent -> ₹1,600 left
        dayOfMonth: 15,
        daysInMonth: 30, // 30 - 15 + 1 = 16 days remaining
      );

      expect(result.daysRemaining, 16);
      expect(result.dailyAllowancePaise, 10000); // ₹100/day
      expect(result.isLowConfidence, isFalse);
    });

    test('returns negative dailyAllowancePaise when over budget', () {
      final result = computeDailySafeToSpend(
        budgetLimitPaise: 100000,
        spentSoFarPaise: 150000, // -50000 remaining
        dayOfMonth: 21,
        daysInMonth: 30, // 10 days remaining
      );

      expect(result.daysRemaining, 10);
      expect(result.dailyAllowancePaise, -5000);
      expect(result.isLowConfidence, isFalse);
    });

    test('marks days 1, 2, and 3 as low confidence and day 4 as normal', () {
      for (final day in [1, 2, 3]) {
        final result = computeDailySafeToSpend(
          budgetLimitPaise: 300000,
          spentSoFarPaise: 10000,
          dayOfMonth: day,
          daysInMonth: 30,
        );
        expect(
          result.isLowConfidence,
          isTrue,
          reason: 'day $day should be low confidence',
        );
      }

      final dayFour = computeDailySafeToSpend(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 10000,
        dayOfMonth: 4,
        daysInMonth: 30,
      );
      expect(dayFour.isLowConfidence, isFalse);
    });

    test('handles zero expenses spent so far', () {
      final result = computeDailySafeToSpend(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 0,
        dayOfMonth: 1,
        daysInMonth: 30,
      );

      expect(result.daysRemaining, 30);
      expect(result.dailyAllowancePaise, 10000);
      expect(result.isLowConfidence, isTrue);
    });

    test('handles last day of month and clamps past month-end to 1 day', () {
      final lastDay = computeDailySafeToSpend(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 265000,
        dayOfMonth: 30,
        daysInMonth: 30,
      );
      expect(lastDay.daysRemaining, 1);
      expect(lastDay.dailyAllowancePaise, 35000);

      final pastEnd = computeDailySafeToSpend(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 265000,
        dayOfMonth: 32,
        daysInMonth: 30,
      );
      expect(pastEnd.daysRemaining, 1);
      expect(pastEnd.dailyAllowancePaise, 35000);
    });
  });

  group('computeBudgetPace', () {
    test('computes mid-month pace when ahead and behind', () {
      final ahead = computeBudgetPace(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 120000,
        dayOfMonth: 15,
        daysInMonth: 30, // expected 150000
      );
      expect(ahead.paceDeltaPaise, 30000);
      expect(ahead.isAheadOfPace, isTrue);

      final behind = computeBudgetPace(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 180000,
        dayOfMonth: 15,
        daysInMonth: 30, // expected 150000
      );
      expect(behind.paceDeltaPaise, -30000);
      expect(behind.isAheadOfPace, isFalse);
    });

    test('reports behind pace when over total budget limit', () {
      final overBudget = computeBudgetPace(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 350000,
        dayOfMonth: 20,
        daysInMonth: 30, // expected 200000
      );
      expect(overBudget.paceDeltaPaise, -150000);
      expect(overBudget.isAheadOfPace, isFalse);
    });

    test('handles zero expenses spent so far as ahead of pace', () {
      final zeroSpent = computeBudgetPace(
        budgetLimitPaise: 300000,
        spentSoFarPaise: 0,
        dayOfMonth: 10,
        daysInMonth: 30,
      );
      expect(zeroSpent.paceDeltaPaise, 100000);
      expect(zeroSpent.isAheadOfPace, isTrue);
    });

    test('tracks pace accurately across days 5, 15, and 28 of a 30-day month', () {
      const limit = 300000; // ₹100/day expected

      // Day 5: expected 50,000
      final day5Ahead = computeBudgetPace(
        budgetLimitPaise: limit,
        spentSoFarPaise: 40000,
        dayOfMonth: 5,
        daysInMonth: 30,
      );
      expect(day5Ahead.paceDeltaPaise, 10000);
      expect(day5Ahead.isAheadOfPace, isTrue);

      final day5Behind = computeBudgetPace(
        budgetLimitPaise: limit,
        spentSoFarPaise: 70000,
        dayOfMonth: 5,
        daysInMonth: 30,
      );
      expect(day5Behind.paceDeltaPaise, -20000);
      expect(day5Behind.isAheadOfPace, isFalse);

      // Day 15: expected 150,000 (exact tie is ahead of pace)
      final day15OnPace = computeBudgetPace(
        budgetLimitPaise: limit,
        spentSoFarPaise: 150000,
        dayOfMonth: 15,
        daysInMonth: 30,
      );
      expect(day15OnPace.paceDeltaPaise, 0);
      expect(day15OnPace.isAheadOfPace, isTrue);

      // Day 28: expected 280,000
      final day28Ahead = computeBudgetPace(
        budgetLimitPaise: limit,
        spentSoFarPaise: 260000,
        dayOfMonth: 28,
        daysInMonth: 30,
      );
      expect(day28Ahead.paceDeltaPaise, 20000);
      expect(day28Ahead.isAheadOfPace, isTrue);

      final day28Behind = computeBudgetPace(
        budgetLimitPaise: limit,
        spentSoFarPaise: 295000,
        dayOfMonth: 28,
        daysInMonth: 30,
      );
      expect(day28Behind.paceDeltaPaise, -15000);
      expect(day28Behind.isAheadOfPace, isFalse);
    });

    test('guards daysInMonth <= 0 by treating it as 1', () {
      final guarded = computeBudgetPace(
        budgetLimitPaise: 100000,
        spentSoFarPaise: 60000,
        dayOfMonth: 1,
        daysInMonth: 0,
      );
      expect(guarded.paceDeltaPaise, 40000);
      expect(guarded.isAheadOfPace, isTrue);
    });
  });
}
