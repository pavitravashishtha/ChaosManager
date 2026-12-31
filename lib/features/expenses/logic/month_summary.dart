import 'package:planner/contracts/expense_contract.dart';
import 'budget_projection.dart';

/// Health status of a monthly budget based on how much has been spent so far.
///
/// - [ok]: spending is under 80% of the budget limit.
/// - [nearLimit]: spending is 80% up to and including 100% of the budget limit.
/// - [over]: spending has exceeded 100% of the budget limit.
enum BudgetStatus { ok, nearLimit, over }

/// Progress snapshot for a single monthly budget (overall or per-tag).
class BudgetProgress {
  /// Creates a [BudgetProgress] snapshot.
  const BudgetProgress({
    required this.tagId,
    required this.limitPaise,
    required this.spentPaise,
    required this.remainingPaise,
    required this.percentUsed,
    required this.status,
  });

  /// Tag ID this budget applies to, or `null` for the overall monthly budget.
  final String? tagId;

  /// Monthly budget cap in whole paise.
  final int limitPaise;

  /// Non-deleted spending counted against this budget in whole paise.
  final int spentPaise;

  /// Remaining budget in whole paise (`limitPaise - spentPaise`).
  ///
  /// Negative when spending has exceeded [limitPaise].
  final int remainingPaise;

  /// Percentage of [limitPaise] spent, computed as a whole integer.
  final int percentUsed;

  /// Threshold classification ([BudgetStatus.ok], [BudgetStatus.nearLimit], or
  /// [BudgetStatus.over]).
  final BudgetStatus status;
}

/// Complete spending and budget summary for one calendar month.
///
/// Built for the future budget & summary UI screen: gives totals, fixed vs.
/// variable breakdown, per-tag spending sorted highest-first, budget statuses,
/// last 7 days of daily spend, top spending category, and (when an overall
/// budget exists) month-end projection, daily safe-to-spend, and pace.
class MonthSummary {
  /// Creates a [MonthSummary].
  const MonthSummary({
    required this.totalSpentPaise,
    required this.fixedSpentPaise,
    required this.variableSpentPaise,
    required this.overallBudgetStatus,
    required this.tagBudgetStatuses,
    required this.tagTotals,
    required this.last7DaysSpend,
    required this.topCategory,
    required this.projectedMonthEndSpendPaise,
    required this.dailySafeToSpend,
    required this.budgetPace,
  });

  /// Total non-deleted spending in the requested month (fixed + variable).
  final int totalSpentPaise;

  /// Total non-deleted spending marked `isFixedCost == true` in the month.
  final int fixedSpentPaise;

  /// Total non-deleted spending marked `isFixedCost == false` in the month.
  final int variableSpentPaise;

  /// Status of the overall monthly budget (`tagId == null`), or `null` if none
  /// is configured for this month.
  final BudgetProgress? overallBudgetStatus;

  /// Per-tag budget statuses keyed by `tagId` for active tag budgets in this
  /// month.
  final Map<String, BudgetProgress> tagBudgetStatuses;

  /// Total spent per `tagId` in the requested month, sorted from highest spend
  /// to lowest. Untagged expenses are grouped under the `null` key.
  final Map<String?, int> tagTotals;

  /// Daily spending totals for the 7 consecutive calendar days ending on
  /// `today` (oldest first, always 7 entries, `0` on days with no spending).
  final List<({DateTime date, int totalPaise})> last7DaysSpend;

  /// Highest-spending tag (or `null` key if untagged spent the most) for the
  /// requested month, or `null` if there are no expenses that month.
  final ({String? tagId, int totalPaise})? topCategory;

  /// Projected total month-end spend in paise, or `null` when no overall
  /// budget exists for the month.
  final int? projectedMonthEndSpendPaise;

  /// Daily safe-to-spend estimate, or `null` when no overall budget exists.
  final ({int dailyAllowancePaise, int daysRemaining, bool isLowConfidence})?
  dailySafeToSpend;

  /// Pace comparison against linear monthly target, or `null` when no overall
  /// budget exists.
  final ({int paceDeltaPaise, bool isAheadOfPace})? budgetPace;
}

/// Formats `(year, month)` as `YYYY-MM` to match [Budget.month].
String formatMonthKey(int year, int month) {
  final y = year.toString().padLeft(4, '0');
  final m = month.toString().padLeft(2, '0');
  return '$y-$m';
}

String? _normalizeTagId(String? tagId) {
  if (tagId == null || tagId.isEmpty) {
    return null;
  }
  return tagId;
}

List<Expense> _activeExpensesForMonth(
  List<Expense> expenses,
  int year,
  int month,
) {
  return expenses
      .where(
        (expense) =>
            !expense.deleted &&
            expense.date.year == year &&
            expense.date.month == month,
      )
      .toList();
}

/// Totals non-deleted expenses by `tagId` for [year] and [month].
///
/// Untagged expenses are grouped under the `null` key. The returned map is
/// ordered from highest total spent to lowest.
Map<String?, int> computeTagTotals({
  required List<Expense> expenses,
  required int year,
  required int month,
}) {
  final totals = <String?, int>{};
  for (final expense in _activeExpensesForMonth(expenses, year, month)) {
    final key = _normalizeTagId(expense.tagId);
    totals[key] = (totals[key] ?? 0) + expense.amountPaise;
  }

  final sortedEntries = totals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return Map<String?, int>.fromEntries(sortedEntries);
}

/// Computes total spent per day for the 7 consecutive days ending on [today].
///
/// Always returns 7 entries ordered oldest to newest, with `0` for days that
/// have no non-deleted expenses. Soft-deleted expenses are ignored.
List<({DateTime date, int totalPaise})> computeLast7DaysSpend({
  required List<Expense> expenses,
  required DateTime today,
}) {
  final totalsByDay = <DateTime, int>{};
  for (final expense in expenses) {
    if (expense.deleted) {
      continue;
    }
    final day = DateTime(
      expense.date.year,
      expense.date.month,
      expense.date.day,
    );
    totalsByDay[day] = (totalsByDay[day] ?? 0) + expense.amountPaise;
  }

  return List.generate(7, (index) {
    final offset = 6 - index;
    final date = DateTime(today.year, today.month, today.day - offset);
    return (date: date, totalPaise: totalsByDay[date] ?? 0);
  });
}

/// Returns the highest-spending category `(tagId, totalPaise)` for [year] and
/// [month], or `null` if there are no non-deleted expenses in that month.
///
/// If untagged expenses make up the highest total, `tagId` in the returned
/// record is `null`.
({String? tagId, int totalPaise})? computeTopCategoryForMonth({
  required List<Expense> expenses,
  required int year,
  required int month,
}) {
  final totals = computeTagTotals(expenses: expenses, year: year, month: month);
  if (totals.isEmpty) {
    return null;
  }
  final top = totals.entries.first;
  return (tagId: top.key, totalPaise: top.value);
}

/// Evaluates a single [Budget] against spending in [year]/[month] using integer
/// arithmetic only.
///
/// Status thresholds:
/// - `ok`: under 80% used
/// - `nearLimit`: 80% up to and including 100% used
/// - `over`: above 100% used (evaluated via exact comparison `spent > limit`
///   so even 1 paisa over is marked `over`)
///
/// A budget limit of `0` never crashes: it is `over` if any amount was spent,
/// otherwise `ok`.
BudgetProgress evaluateBudgetStatus({
  required Budget budget,
  required int spentPaise,
}) {
  final limitPaise = budget.limitPaise;
  final remainingPaise = limitPaise - spentPaise;

  final int percentUsed;
  final BudgetStatus status;

  if (limitPaise <= 0) {
    percentUsed = spentPaise > 0 ? 100 : 0;
    status = spentPaise > 0 ? BudgetStatus.over : BudgetStatus.ok;
  } else {
    percentUsed = (spentPaise * 100) ~/ limitPaise;
    if (spentPaise > limitPaise) {
      status = BudgetStatus.over;
    } else if (spentPaise * 100 >= limitPaise * 80) {
      status = BudgetStatus.nearLimit;
    } else {
      status = BudgetStatus.ok;
    }
  }

  return BudgetProgress(
    tagId: _normalizeTagId(budget.tagId),
    limitPaise: limitPaise,
    spentPaise: spentPaise,
    remainingPaise: remainingPaise,
    percentUsed: percentUsed,
    status: status,
  );
}

/// Computes [BudgetProgress] for every active (non-deleted) [Budget] matching
/// [year] and [month].
///
/// Overall budgets (`tagId == null` or empty) are measured against all
/// non-deleted spending in that month; per-tag budgets are measured against
/// spending with the matching `tagId`.
List<BudgetProgress> computeBudgetStatusesForMonth({
  required List<Expense> expenses,
  required List<Budget> budgets,
  required int year,
  required int month,
}) {
  final monthKey = formatMonthKey(year, month);
  final tagTotals = computeTagTotals(
    expenses: expenses,
    year: year,
    month: month,
  );
  final totalSpent = tagTotals.values.fold<int>(0, (sum, v) => sum + v);

  final statuses = <BudgetProgress>[];
  for (final budget in budgets) {
    if (budget.deleted || budget.month != monthKey) {
      continue;
    }
    final tagId = _normalizeTagId(budget.tagId);
    final spent = tagId == null ? totalSpent : (tagTotals[tagId] ?? 0);
    statuses.add(evaluateBudgetStatus(budget: budget, spentPaise: spent));
  }
  return statuses;
}

int _effectiveDayOfMonth({
  required int year,
  required int month,
  required int daysInMonth,
  required DateTime today,
}) {
  if (year == today.year && month == today.month) {
    return today.day;
  }
  final isPastMonth =
      year < today.year || (year == today.year && month < today.month);
  return isPastMonth ? daysInMonth : 1;
}

/// Builds a complete [MonthSummary] for [year] and [month] as of [today].
///
/// Reuses `budget_projection.dart` for month-end projection, daily
/// safe-to-spend, and pace whenever an overall monthly budget (`tagId == null`
/// or empty) exists; when no overall budget exists, those three fields are
/// `null`.
///
/// If [today] falls outside the requested month, past months use the last day
/// of the month and future months use day `1`.
MonthSummary summarizeMonth({
  required List<Expense> expenses,
  required List<Budget> budgets,
  required int year,
  required int month,
  required DateTime today,
}) {
  final activeExpenses = _activeExpensesForMonth(expenses, year, month);

  var fixedSpentPaise = 0;
  var variableSpentPaise = 0;
  for (final expense in activeExpenses) {
    if (expense.isFixedCost) {
      fixedSpentPaise += expense.amountPaise;
    } else {
      variableSpentPaise += expense.amountPaise;
    }
  }
  final totalSpentPaise = fixedSpentPaise + variableSpentPaise;

  final tagTotals = computeTagTotals(
    expenses: activeExpenses,
    year: year,
    month: month,
  );
  final topCategory = tagTotals.isEmpty
      ? null
      : (tagId: tagTotals.entries.first.key, totalPaise: tagTotals.entries.first.value);

  final statuses = computeBudgetStatusesForMonth(
    expenses: activeExpenses,
    budgets: budgets,
    year: year,
    month: month,
  );

  BudgetProgress? overallBudgetStatus;
  final tagBudgetStatuses = <String, BudgetProgress>{};
  for (final progress in statuses) {
    if (progress.tagId == null) {
      overallBudgetStatus = progress;
    } else {
      tagBudgetStatuses[progress.tagId!] = progress;
    }
  }

  final last7DaysSpend = computeLast7DaysSpend(
    expenses: expenses,
    today: today,
  );

  final int? projectedMonthEndSpendPaise;
  final ({int dailyAllowancePaise, int daysRemaining, bool isLowConfidence})?
  dailySafeToSpend;
  final ({int paceDeltaPaise, bool isAheadOfPace})? budgetPace;

  if (overallBudgetStatus == null) {
    projectedMonthEndSpendPaise = null;
    dailySafeToSpend = null;
    budgetPace = null;
  } else {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final dayOfMonth = _effectiveDayOfMonth(
      year: year,
      month: month,
      daysInMonth: daysInMonth,
      today: today,
    );

    projectedMonthEndSpendPaise = projectMonthEndSpendPaise(
      variableSpentPaise: variableSpentPaise,
      fixedSpentPaise: fixedSpentPaise,
      dayOfMonth: dayOfMonth,
      daysInMonth: daysInMonth,
    );
    dailySafeToSpend = computeDailySafeToSpend(
      budgetLimitPaise: overallBudgetStatus.limitPaise,
      spentSoFarPaise: totalSpentPaise,
      dayOfMonth: dayOfMonth,
      daysInMonth: daysInMonth,
    );
    budgetPace = computeBudgetPace(
      budgetLimitPaise: overallBudgetStatus.limitPaise,
      spentSoFarPaise: totalSpentPaise,
      dayOfMonth: dayOfMonth,
      daysInMonth: daysInMonth,
    );
  }

  return MonthSummary(
    totalSpentPaise: totalSpentPaise,
    fixedSpentPaise: fixedSpentPaise,
    variableSpentPaise: variableSpentPaise,
    overallBudgetStatus: overallBudgetStatus,
    tagBudgetStatuses: tagBudgetStatuses,
    tagTotals: tagTotals,
    last7DaysSpend: last7DaysSpend,
    topCategory: topCategory,
    projectedMonthEndSpendPaise: projectedMonthEndSpendPaise,
    dailySafeToSpend: dailySafeToSpend,
    budgetPace: budgetPace,
  );
}
