/// Data model representing a single expense record.
class Expense {
  /// Creates an immutable [Expense] record.
  const Expense({
    required this.id,
    required this.amountPaise,
    this.tagId,
    required this.date,
    this.note,
    this.paymentMethod,
    this.isFixedCost = false,
    required this.updatedAt,
    this.deleted = false,
  });

  /// Unique identifier (UUID) for this expense.
  final String id;

  /// Expense amount stored as whole paise (never a decimal).
  final int amountPaise;

  /// Optional identifier of the tag/category associated with this expense.
  final String? tagId;

  /// Date on which the expense occurred.
  final DateTime date;

  /// Optional free-text note describing the expense.
  final String? note;

  /// Optional payment method used for this expense (e.g. cash, UPI, card).
  final String? paymentMethod;

  /// Whether this expense is a fixed recurring cost.
  final bool isFixedCost;

  /// Timestamp of the last modification, in UTC.
  final DateTime updatedAt;

  /// Whether this record has been soft-deleted.
  final bool deleted;
}

/// Contract for operations on individual expense records.
abstract class ExpenseContract {
  /// Adds a new [expense] record.
  Future<void> addExpense(Expense expense);

  /// Updates an existing [expense] record identified by [Expense.id].
  Future<void> editExpense(Expense expense);

  /// Soft-deletes the expense with the given [id] by setting `deleted = true`.
  ///
  /// Implementations must never perform a hard delete.
  Future<void> softDeleteExpense(String id);

  /// Returns all non-deleted expenses for the given [year] and [month] (1–12).
  Future<List<Expense>> getExpensesForMonth(int year, int month);

  /// Returns up to [limit] non-deleted expenses ordered most recent first.
  ///
  /// Intended for the future "repeat" shortcut feature.
  Future<List<Expense>> getRecentExpenses({int limit = 10});
}

/// Data model representing a monthly budget record.
class Budget {
  /// Creates an immutable [Budget] record.
  const Budget({
    required this.id,
    required this.month,
    this.tagId,
    required this.limitPaise,
    required this.updatedAt,
    this.deleted = false,
  });

  /// Unique identifier (UUID) for this budget.
  final String id;

  /// Target month in `YYYY-MM` format.
  final String month;

  /// Optional tag identifier for a per-tag budget.
  ///
  /// A `null` or empty value represents an overall monthly budget.
  final String? tagId;

  /// Budget limit stored as whole paise (never a decimal).
  final int limitPaise;

  /// Timestamp of the last modification, in UTC.
  final DateTime updatedAt;

  /// Whether this record has been soft-deleted.
  final bool deleted;
}

/// Contract for operations on monthly budgets.
abstract class BudgetContract {
  /// Creates or updates a monthly [budget] record.
  Future<void> setBudget(Budget budget);

  /// Returns all non-deleted budgets for the given [month] (`YYYY-MM`).
  Future<List<Budget>> getBudgetsForMonth(String month);

  /// Soft-deletes the budget with the given [id] by setting `deleted = true`.
  ///
  /// Implementations must never perform a hard delete.
  Future<void> softDeleteBudget(String id);
}
