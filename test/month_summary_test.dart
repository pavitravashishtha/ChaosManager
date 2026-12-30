import 'package:chaos_manager/features/expenses/contracts/expense_contract.dart';
import 'package:chaos_manager/features/expenses/logic/month_summary.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense({
  required String id,
  required int amountPaise,
  String? tagId,
  required DateTime date,
  bool isFixedCost = false,
  bool deleted = false,
}) {
  return Expense(
    id: id,
    amountPaise: amountPaise,
    tagId: tagId,
    date: date,
    isFixedCost: isFixedCost,
    updatedAt: DateTime.utc(2026, 12, 15),
    deleted: deleted,
  );
}

Budget _budget({
  required String id,
  required String month,
  String? tagId,
  required int limitPaise,
  bool deleted = false,
}) {
  return Budget(
    id: id,
    month: month,
    tagId: tagId,
    limitPaise: limitPaise,
    updatedAt: DateTime.utc(2026, 12, 1),
    deleted: deleted,
  );
}

void main() {
  group('computeTagTotals', () {
    test('totals non-deleted month expenses sorted highest to lowest with untagged under null', () {
      final expenses = [
        _expense(
          id: 'e1',
          amountPaise: 15000,
          tagId: 'tag-food',
          date: DateTime(2026, 12, 5),
        ),
        _expense(
          id: 'e2',
          amountPaise: 25000,
          tagId: 'tag-food',
          date: DateTime(2026, 12, 12),
        ),
        _expense(
          id: 'e3',
          amountPaise: 60000,
          tagId: null,
          date: DateTime(2026, 12, 10),
        ),
        _expense(
          id: 'e4',
          amountPaise: 10000,
          tagId: 'tag-travel',
          date: DateTime(2026, 12, 11),
        ),
        // Excluded: wrong month & deleted
        _expense(
          id: 'e5',
          amountPaise: 99900,
          tagId: 'tag-travel',
          date: DateTime(2026, 11, 20),
        ),
        _expense(
          id: 'e6',
          amountPaise: 88800,
          tagId: 'tag-food',
          date: DateTime(2026, 12, 14),
          deleted: true,
        ),
      ];

      final totals = computeTagTotals(
        expenses: expenses,
        year: 2026,
        month: 12,
      );

      expect(totals.keys.toList(), [null, 'tag-food', 'tag-travel']);
      expect(totals[null], 60000);
      expect(totals['tag-food'], 40000);
      expect(totals['tag-travel'], 10000);
    });
  });

  group('evaluateBudgetStatus thresholds', () {
    test('marks under 80% as ok, exactly 80% and 100% as nearLimit, and >100% as over', () {
      final budget = _budget(id: 'b1', month: '2026-12', limitPaise: 10000);

      final under = evaluateBudgetStatus(budget: budget, spentPaise: 7999);
      expect(under.status, BudgetStatus.ok);
      expect(under.percentUsed, 79);
      expect(under.remainingPaise, 2001);

      final at80 = evaluateBudgetStatus(budget: budget, spentPaise: 8000);
      expect(at80.status, BudgetStatus.nearLimit);
      expect(at80.percentUsed, 80);
      expect(at80.remainingPaise, 2000);

      final at100 = evaluateBudgetStatus(budget: budget, spentPaise: 10000);
      expect(at100.status, BudgetStatus.nearLimit);
      expect(at100.percentUsed, 100);
      expect(at100.remainingPaise, 0);

      // Even 1 paisa over 100% must be over (not truncated back to nearLimit).
      final onePaisaOver = evaluateBudgetStatus(budget: budget, spentPaise: 10001);
      expect(onePaisaOver.status, BudgetStatus.over);
      expect(onePaisaOver.remainingPaise, -1);

      final wellOver = evaluateBudgetStatus(budget: budget, spentPaise: 12500);
      expect(wellOver.status, BudgetStatus.over);
      expect(wellOver.percentUsed, 125);
      expect(wellOver.remainingPaise, -2500);
    });

    test('handles zero limit without crashing', () {
      final zeroBudget = _budget(id: 'b0', month: '2026-12', limitPaise: 0);

      final nothingSpent = evaluateBudgetStatus(
        budget: zeroBudget,
        spentPaise: 0,
      );
      expect(nothingSpent.status, BudgetStatus.ok);
      expect(nothingSpent.percentUsed, 0);
      expect(nothingSpent.remainingPaise, 0);

      final somethingSpent = evaluateBudgetStatus(
        budget: zeroBudget,
        spentPaise: 500,
      );
      expect(somethingSpent.status, BudgetStatus.over);
      expect(somethingSpent.percentUsed, 100);
      expect(somethingSpent.remainingPaise, -500);
    });
  });

  group('computeLast7DaysSpend', () {
    test('always returns 7 entries ending on today with zero for empty days', () {
      final today = DateTime(2026, 12, 3);
      final expenses = [
        // Outside 7-day window (Nov 26)
        _expense(
          id: 'old',
          amountPaise: 9000,
          date: DateTime(2026, 11, 26),
        ),
        // Inside window across month boundary (Nov 27, Nov 30, Dec 3)
        _expense(
          id: 'nov27',
          amountPaise: 1500,
          date: DateTime(2026, 11, 27, 18),
        ),
        _expense(
          id: 'nov30-a',
          amountPaise: 2000,
          date: DateTime(2026, 11, 30, 9),
        ),
        _expense(
          id: 'nov30-b',
          amountPaise: 500,
          date: DateTime(2026, 11, 30, 21),
        ),
        _expense(
          id: 'dec3',
          amountPaise: 4000,
          date: DateTime(2026, 12, 3, 10),
        ),
        // Deleted on Dec 2 must be ignored
        _expense(
          id: 'dec2-del',
          amountPaise: 7000,
          date: DateTime(2026, 12, 2),
          deleted: true,
        ),
      ];

      final last7 = computeLast7DaysSpend(expenses: expenses, today: today);

      expect(last7, hasLength(7));
      expect(last7, [
        (date: DateTime(2026, 11, 27), totalPaise: 1500),
        (date: DateTime(2026, 11, 28), totalPaise: 0),
        (date: DateTime(2026, 11, 29), totalPaise: 0),
        (date: DateTime(2026, 11, 30), totalPaise: 2500),
        (date: DateTime(2026, 12, 1), totalPaise: 0),
        (date: DateTime(2026, 12, 2), totalPaise: 0),
        (date: DateTime(2026, 12, 3), totalPaise: 4000),
      ]);
    });
  });

  group('computeTopCategoryForMonth', () {
    test('returns top category or null when month has no expenses', () {
      expect(
        computeTopCategoryForMonth(expenses: const [], year: 2026, month: 12),
        isNull,
      );

      final expenses = [
        _expense(
          id: '1',
          amountPaise: 12000,
          tagId: 'tag-food',
          date: DateTime(2026, 12, 4),
        ),
        _expense(
          id: '2',
          amountPaise: 30000,
          tagId: 'tag-rent',
          date: DateTime(2026, 12, 1),
          isFixedCost: true,
        ),
      ];

      expect(
        computeTopCategoryForMonth(expenses: expenses, year: 2026, month: 12),
        (tagId: 'tag-rent', totalPaise: 30000),
      );
    });
  });

  group('summarizeMonth', () {
    test('handles normal mid-month with fixed vs variable projection, tag without budget, untagged, and exclusions', () {
      final today = DateTime(2026, 12, 15);
      final expenses = [
        // Variable food: 45,000
        _expense(
          id: 'e1',
          amountPaise: 45000,
          tagId: 'tag-food',
          date: DateTime(2026, 12, 5),
        ),
        // Fixed rent: 1,000,000 (not scaled in projection!)
        _expense(
          id: 'e2',
          amountPaise: 1000000,
          tagId: 'tag-rent',
          date: DateTime(2026, 12, 1),
          isFixedCost: true,
        ),
        // Untagged variable: 15,000 (no tag budget)
        _expense(
          id: 'e3',
          amountPaise: 15000,
          tagId: null,
          date: DateTime(2026, 12, 10),
        ),
        // Travel variable: 30,000 (no tag budget)
        _expense(
          id: 'e4',
          amountPaise: 30000,
          tagId: 'tag-travel',
          date: DateTime(2026, 12, 12),
        ),
        // Excluded: other month & deleted
        _expense(
          id: 'other-month',
          amountPaise: 500000,
          tagId: 'tag-food',
          date: DateTime(2026, 11, 28),
        ),
        _expense(
          id: 'deleted-exp',
          amountPaise: 500000,
          tagId: 'tag-food',
          date: DateTime(2026, 12, 8),
          deleted: true,
        ),
      ];

      final budgets = [
        _budget(
          id: 'b-overall',
          month: '2026-12',
          tagId: null,
          limitPaise: 1500000,
        ),
        _budget(
          id: 'b-food',
          month: '2026-12',
          tagId: 'tag-food',
          limitPaise: 50000,
        ),
        // Excluded: deleted budget & wrong month budget
        _budget(
          id: 'b-travel-del',
          month: '2026-12',
          tagId: 'tag-travel',
          limitPaise: 10000,
          deleted: true,
        ),
        _budget(
          id: 'b-nov',
          month: '2026-11',
          tagId: 'tag-travel',
          limitPaise: 10000,
        ),
      ];

      final summary = summarizeMonth(
        expenses: expenses,
        budgets: budgets,
        year: 2026,
        month: 12,
        today: today,
      );

      // Total = 45,000 + 1,000,000 + 15,000 + 30,000 = 1,090,000
      expect(summary.totalSpentPaise, 1090000);
      expect(summary.fixedSpentPaise, 1000000);
      expect(summary.variableSpentPaise, 90000);

      // Per-tag totals sorted descending (tag-travel has no budget but appears here)
      expect(summary.tagTotals.keys.toList(), [
        'tag-rent',
        'tag-food',
        'tag-travel',
        null,
      ]);
      expect(summary.tagTotals['tag-travel'], 30000);
      expect(summary.tagTotals[null], 15000);
      expect(summary.topCategory, (tagId: 'tag-rent', totalPaise: 1000000));

      // Overall budget status (1,090,000 / 1,500,000 = 72% -> ok)
      expect(summary.overallBudgetStatus, isNotNull);
      expect(summary.overallBudgetStatus!.status, BudgetStatus.ok);
      expect(summary.overallBudgetStatus!.percentUsed, 72);
      expect(summary.overallBudgetStatus!.remainingPaise, 410000);

      // Tag budget statuses: only active tag-food budget (45,000 / 50,000 = 90% -> nearLimit)
      expect(summary.tagBudgetStatuses.keys, ['tag-food']);
      expect(summary.tagBudgetStatuses['tag-food']!.status, BudgetStatus.nearLimit);
      expect(summary.tagBudgetStatuses['tag-food']!.percentUsed, 90);

      // Projection: variable 90,000 / 15 * 31 = 186,000 + fixed 1,000,000 = 1,186,000
      expect(summary.projectedMonthEndSpendPaise, 1186000);

      // Safe-to-spend: 410,000 / (31 - 15 + 1 = 17 days) = 24,117
      expect(summary.dailySafeToSpend, (
        dailyAllowancePaise: 24117,
        daysRemaining: 17,
        isLowConfidence: false,
      ));

      // Pace: expected 1,500,000 * 15 ~/ 31 = 725,806; 725,806 - 1,090,000 = -364,194
      expect(summary.budgetPace, (
        paceDeltaPaise: -364194,
        isAheadOfPace: false,
      ));

      expect(summary.last7DaysSpend, hasLength(7));
    });

    test('returns null projection, safe-to-spend, and pace when no budgets exist', () {
      final summary = summarizeMonth(
        expenses: [
          _expense(
            id: 'e1',
            amountPaise: 25000,
            tagId: 'tag-food',
            date: DateTime(2026, 12, 5),
          ),
        ],
        budgets: const [],
        year: 2026,
        month: 12,
        today: DateTime(2026, 12, 10),
      );

      expect(summary.totalSpentPaise, 25000);
      expect(summary.overallBudgetStatus, isNull);
      expect(summary.tagBudgetStatuses, isEmpty);
      expect(summary.projectedMonthEndSpendPaise, isNull);
      expect(summary.dailySafeToSpend, isNull);
      expect(summary.budgetPace, isNull);
    });

    test('uses last day of month for past months and day 1 for future months', () {
      final expenses = [
        _expense(
          id: 'nov1',
          amountPaise: 30000,
          tagId: 'tag-food',
          date: DateTime(2026, 11, 10),
        ),
      ];
      final budgets = [
        _budget(
          id: 'b-nov',
          month: '2026-11',
          limitPaise: 100000,
        ),
        _budget(
          id: 'b-jan',
          month: '2027-01',
          limitPaise: 100000,
        ),
      ];

      // Past month (Nov 2026, 30 days) viewed on Dec 15 -> dayOfMonth = 30
      final pastSummary = summarizeMonth(
        expenses: expenses,
        budgets: budgets,
        year: 2026,
        month: 11,
        today: DateTime(2026, 12, 15),
      );
      expect(pastSummary.projectedMonthEndSpendPaise, 30000);
      expect(pastSummary.dailySafeToSpend, (
        dailyAllowancePaise: 70000,
        daysRemaining: 1,
        isLowConfidence: false,
      ));
      expect(pastSummary.budgetPace, (
        paceDeltaPaise: 70000,
        isAheadOfPace: true,
      ));

      // Future month (Jan 2027, 31 days) viewed on Dec 15 -> dayOfMonth = 1
      final futureSummary = summarizeMonth(
        expenses: const [],
        budgets: budgets,
        year: 2027,
        month: 1,
        today: DateTime(2026, 12, 15),
      );
      expect(futureSummary.topCategory, isNull);
      expect(futureSummary.projectedMonthEndSpendPaise, 0);
      expect(futureSummary.dailySafeToSpend, (
        dailyAllowancePaise: 100000 ~/ 31,
        daysRemaining: 31,
        isLowConfidence: true,
      ));
    });

    test('handles an empty month with no expenses or budgets', () {
      final summary = summarizeMonth(
        expenses: const [],
        budgets: const [],
        year: 2026,
        month: 12,
        today: DateTime(2026, 12, 10),
      );

      expect(summary.totalSpentPaise, 0);
      expect(summary.fixedSpentPaise, 0);
      expect(summary.variableSpentPaise, 0);
      expect(summary.tagTotals, isEmpty);
      expect(summary.topCategory, isNull);
      expect(summary.overallBudgetStatus, isNull);
      expect(summary.tagBudgetStatuses, isEmpty);
      expect(summary.projectedMonthEndSpendPaise, isNull);
      expect(summary.dailySafeToSpend, isNull);
      expect(summary.budgetPace, isNull);
      expect(summary.last7DaysSpend, hasLength(7));
      expect(
        summary.last7DaysSpend.every((entry) => entry.totalPaise == 0),
        isTrue,
      );
    });
  });
}
