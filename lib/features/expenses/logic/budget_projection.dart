/// Projects total month-end spending in paise from spending recorded so far.
///
/// Variable (non-fixed) spending ([variableSpentPaise]) is projected forward
/// linearly across the full month (`variableSpentPaise / dayOfMonth * daysInMonth`),
/// while [fixedSpentPaise] (such as rent or subscriptions) is added back at its
/// actual amount without scaling.
///
/// If [dayOfMonth] is `<= 0`, no linear projection is possible without dividing
/// by zero, so `variableSpentPaise + fixedSpentPaise` is returned unprojected.
int projectMonthEndSpendPaise({
  required int variableSpentPaise,
  required int fixedSpentPaise,
  required int dayOfMonth,
  required int daysInMonth,
}) {
  if (dayOfMonth <= 0) {
    return variableSpentPaise + fixedSpentPaise;
  }
  final projectedVariablePaise =
      (variableSpentPaise / dayOfMonth * daysInMonth).round();
  return projectedVariablePaise + fixedSpentPaise;
}

/// Computes how much the user can safely spend per remaining day of the month.
///
/// Returns a record with:
/// - `dailyAllowancePaise`: remaining budget divided across `daysRemaining`
///   (today counts as a remaining day). If the user is already over budget,
///   this value is negative—UI should surface the overage rather than clamping
///   it to zero.
/// - `daysRemaining`: `daysInMonth - dayOfMonth + 1`, clamped to at least `1`
///   on the last day or past month-end so callers never divide by zero.
/// - `isLowConfidence`: `true` during the first 3 days of the month
///   (`dayOfMonth <= 3`). "Low confidence" means too few days have elapsed to
///   establish a reliable spending pattern, so the UI should label or style
///   this figure as a rough early-month estimate.
({int dailyAllowancePaise, int daysRemaining, bool isLowConfidence})
computeDailySafeToSpend({
  required int budgetLimitPaise,
  required int spentSoFarPaise,
  required int dayOfMonth,
  required int daysInMonth,
}) {
  final rawDaysRemaining = daysInMonth - dayOfMonth + 1;
  final daysRemaining = rawDaysRemaining <= 0 ? 1 : rawDaysRemaining;
  final remainingBudgetPaise = budgetLimitPaise - spentSoFarPaise;
  final dailyAllowancePaise = remainingBudgetPaise ~/ daysRemaining;
  final isLowConfidence = dayOfMonth <= 3;

  return (
    dailyAllowancePaise: dailyAllowancePaise,
    daysRemaining: daysRemaining,
    isLowConfidence: isLowConfidence,
  );
}

/// Compares actual spending so far against a steady linear monthly budget pace.
///
/// Computes the expected spend by [dayOfMonth] as
/// `budgetLimitPaise * dayOfMonth ~/ daysInMonth`, then subtracts
/// [spentSoFarPaise].
///
/// Returns a record with:
/// - `paceDeltaPaise`: how far under (`>= 0`) or over (`< 0`) the linear target
///   spending is right now.
/// - `isAheadOfPace`: `true` when `paceDeltaPaise >= 0`. "Ahead of pace" means
///   the user has spent the same or less than expected for this point in the
///   month (on track or under budget, with cushion remaining); `false` means
///   spending is running faster than the monthly budget allows.
///
/// Guards `daysInMonth <= 0` by treating it as `1` so invalid inputs cannot
/// cause a division-by-zero crash.
({int paceDeltaPaise, bool isAheadOfPace}) computeBudgetPace({
  required int budgetLimitPaise,
  required int spentSoFarPaise,
  required int dayOfMonth,
  required int daysInMonth,
}) {
  final safeDaysInMonth = daysInMonth <= 0 ? 1 : daysInMonth;
  final expectedSpendByNow = budgetLimitPaise * dayOfMonth ~/ safeDaysInMonth;
  final paceDeltaPaise = expectedSpendByNow - spentSoFarPaise;
  final isAheadOfPace = paceDeltaPaise >= 0;

  return (paceDeltaPaise: paceDeltaPaise, isAheadOfPace: isAheadOfPace);
}
