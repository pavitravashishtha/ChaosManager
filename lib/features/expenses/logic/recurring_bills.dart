import 'package:planner/contracts/expense_contract.dart';
import 'package:uuid/uuid.dart';

/// How often a [RecurringBill] repeats.
enum BillFrequency { daily, weekly, monthly, yearly }

/// A scheduled recurring bill (such as rent, Netflix, or a mobile plan) that
/// should be flagged before it is due and optionally auto-posted as a fixed
/// [Expense] on its due date.
class RecurringBill {
  /// Creates an immutable [RecurringBill].
  const RecurringBill({
    required this.id,
    required this.name,
    required this.amountPaise,
    this.tagId,
    required this.frequency,
    required this.anchorDate,
    this.reminderDaysBefore = 1,
    this.lastGeneratedDate,
    required this.updatedAt,
    this.deleted = false,
  });

  /// Unique identifier (UUID) for this bill.
  final String id;

  /// Human-readable name (for example, `"Netflix"` or `"Rent"`).
  final String name;

  /// Bill amount stored as whole paise (never a decimal).
  final int amountPaise;

  /// Optional category tag ID associated with this bill.
  final String? tagId;

  /// Repeat cadence for this bill.
  final BillFrequency frequency;

  /// First or reference due date from which future due dates are computed.
  final DateTime anchorDate;

  /// How many days before the due date to trigger a reminder (defaults to `1`).
  final int reminderDaysBefore;

  /// Last calendar date an expense was auto-posted for this bill, or `null`
  /// if never generated yet.
  final DateTime? lastGeneratedDate;

  /// Timestamp of the last modification, in UTC.
  final DateTime updatedAt;

  /// Whether this bill has been soft-deleted.
  final bool deleted;
}

const Uuid _uuid = Uuid();

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

int _daysBetweenDates(DateTime start, DateTime end) {
  final utcStart = DateTime.utc(start.year, start.month, start.day);
  final utcEnd = DateTime.utc(end.year, end.month, end.day);
  return utcEnd.difference(utcStart).inDays;
}

DateTime _clampedDate(int year, int month, int desiredDay) {
  final lastDayOfMonth = DateTime(year, month + 1, 0).day;
  final day = desiredDay > lastDayOfMonth ? lastDayOfMonth : desiredDay;
  return DateTime(year, month, day);
}

/// Returns the next due date for [bill] that falls on or after [onOrAfter].
///
/// - If [onOrAfter] is on or before [RecurringBill.anchorDate], `anchorDate`
///   itself is returned.
/// - `daily`: repeats every 1 day from `anchorDate`.
/// - `weekly`: repeats every 7 days from `anchorDate`.
/// - `monthly`: uses the same day-of-month as `anchorDate`, clamped to the
///   month's last day when a month is shorter (e.g. 31st -> 30th or Feb 28/29).
/// - `yearly`: uses the same month and day each year, clamped to Feb 28 when
///   `anchorDate` is Feb 29 in a non-leap year.
DateTime nextDueDate(RecurringBill bill, {required DateTime onOrAfter}) {
  final anchor = _dateOnly(bill.anchorDate);
  final target = _dateOnly(onOrAfter);

  if (!target.isAfter(anchor)) {
    return anchor;
  }

  switch (bill.frequency) {
    case BillFrequency.daily:
      return target;
    case BillFrequency.weekly:
      final diff = _daysBetweenDates(anchor, target);
      final remainder = diff % 7;
      final addDays = remainder == 0 ? 0 : 7 - remainder;
      return DateTime(target.year, target.month, target.day + addDays);
    case BillFrequency.monthly:
      final candidate = _clampedDate(target.year, target.month, anchor.day);
      if (!candidate.isBefore(target)) {
        return candidate;
      }
      final nextMonth = DateTime(target.year, target.month + 1, 1);
      return _clampedDate(nextMonth.year, nextMonth.month, anchor.day);
    case BillFrequency.yearly:
      final candidate = _clampedDate(target.year, anchor.month, anchor.day);
      if (!candidate.isBefore(target)) {
        return candidate;
      }
      return _clampedDate(target.year + 1, anchor.month, anchor.day);
  }
}

/// "Due soon" check: returns `true` when [bill]'s next due date on or after
/// [from] falls within `[from, from + days]` inclusive.
///
/// Use this (and [billsDueWithin]) to populate a "Due soon" list in the UI.
/// Unlike [shouldRemind] (which fires on one specific advance day) and
/// [expenseForDueBill] (which auto-posts on the due date itself), this checks
/// whether a bill appears anywhere in the upcoming window.
bool isDueWithin(
  RecurringBill bill, {
  required DateTime from,
  required int days,
}) {
  if (days < 0) {
    return false;
  }
  final start = _dateOnly(from);
  final end = DateTime(start.year, start.month, start.day + days);
  final due = nextDueDate(bill, onOrAfter: start);
  return !due.isBefore(start) && !due.isAfter(end);
}

/// Returns all non-deleted bills from [bills] that are due within
/// `[from, from + days]` inclusive, sorted by their next due date ascending
/// (soonest due first).
///
/// Intended for the "Due soon" section of the bills UI.
List<RecurringBill> billsDueWithin(
  List<RecurringBill> bills, {
  required DateTime from,
  required int days,
}) {
  if (days < 0 || bills.isEmpty) {
    return const [];
  }
  final start = _dateOnly(from);
  final matches = <({RecurringBill bill, DateTime dueDate})>[];

  for (final bill in bills) {
    if (bill.deleted) {
      continue;
    }
    if (isDueWithin(bill, from: start, days: days)) {
      matches.add((bill: bill, dueDate: nextDueDate(bill, onOrAfter: start)));
    }
  }

  matches.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  return matches.map((m) => m.bill).toList();
}

/// "Remind" check: returns `true` when [today] is exactly
/// [RecurringBill.reminderDaysBefore] days before the bill's next due date.
///
/// Use this to trigger a pre-due notification or banner (for example, 1 day
/// before rent is due). Unlike [isDueWithin] (a multi-day "due soon" window)
/// and [expenseForDueBill] (auto-posting on the due date itself), this only
/// triggers on the configured reminder day ahead of the due date.
bool shouldRemind(RecurringBill bill, {required DateTime today}) {
  if (bill.deleted || bill.reminderDaysBefore < 0) {
    return false;
  }
  final todayDate = _dateOnly(today);
  final due = nextDueDate(bill, onOrAfter: todayDate);
  final daysUntilDue = _daysBetweenDates(todayDate, due);
  return daysUntilDue == bill.reminderDaysBefore;
}

/// "Auto-post" helper: builds a fixed [Expense] if [bill] is due on [today]
/// and has not already been auto-generated on [today].
///
/// Returns `null` if [bill] is deleted, not due today, or
/// [RecurringBill.lastGeneratedDate] is already [today] (preventing duplicate
/// entries if this runs multiple times in one day).
///
/// Unlike [isDueWithin] ("due soon" display) and [shouldRemind] (advance
/// notification), this produces the actual [Expense] record on the due date
/// itself. It is pure and does not save anything or mutate [bill]; the caller
/// must persist the returned expense via `ExpenseContract.addExpense` and
/// update `lastGeneratedDate` separately.
Expense? expenseForDueBill(RecurringBill bill, {required DateTime today}) {
  if (bill.deleted) {
    return null;
  }
  final todayDate = _dateOnly(today);
  final due = nextDueDate(bill, onOrAfter: todayDate);
  if (due != todayDate) {
    return null;
  }

  final lastGenerated = bill.lastGeneratedDate;
  if (lastGenerated != null && _dateOnly(lastGenerated) == todayDate) {
    return null;
  }

  return Expense(
    id: _uuid.v4(),
    amountPaise: bill.amountPaise,
    tagId: bill.tagId,
    date: todayDate,
    note: 'Auto: ${bill.name}',
    isFixedCost: true,
    updatedAt: DateTime.now().toUtc(),
  );
}
