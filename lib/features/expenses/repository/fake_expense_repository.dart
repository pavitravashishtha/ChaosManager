import 'package:planner/contracts/expense_contract.dart';

/// Fake, in-memory implementation of [ExpenseContract] for local development
/// and testing.
///
/// Intended as a drop-in stand-in to be swapped for a real Drift-backed
/// implementation later without changing any code that depends on
/// [ExpenseContract].
class FakeExpenseRepository implements ExpenseContract {
  /// Creates an in-memory [FakeExpenseRepository], optionally seeded with
  /// [initialExpenses].
  FakeExpenseRepository({Iterable<Expense> initialExpenses = const []}) {
    for (final expense in initialExpenses) {
      _expenses[expense.id] = expense;
    }
  }

  final Map<String, Expense> _expenses = {};

  /// Read-only snapshot of all stored records (including soft-deleted ones),
  /// useful for inspection in tests and local debugging.
  List<Expense> get allExpenses => List.unmodifiable(_expenses.values);

  @override
  Future<void> addExpense(Expense expense) {
    _expenses[expense.id] = expense;
    return Future.value();
  }

  @override
  Future<void> editExpense(Expense expense) {
    if (_expenses.containsKey(expense.id)) {
      _expenses[expense.id] = expense;
    }
    return Future.value();
  }

  @override
  Future<void> softDeleteExpense(String id) {
    final existing = _expenses[id];
    if (existing != null) {
      _expenses[id] = Expense(
        id: existing.id,
        amountPaise: existing.amountPaise,
        tagId: existing.tagId,
        date: existing.date,
        note: existing.note,
        paymentMethod: existing.paymentMethod,
        isFixedCost: existing.isFixedCost,
        updatedAt: existing.updatedAt,
        deleted: true,
      );
    }
    return Future.value();
  }

  @override
  Future<List<Expense>> getExpensesForMonth(int year, int month) {
    final results = _expenses.values
        .where(
          (expense) =>
              !expense.deleted &&
              expense.date.year == year &&
              expense.date.month == month,
        )
        .toList();
    return Future.value(results);
  }

  @override
  Future<List<Expense>> getRecentExpenses({int limit = 10}) {
    if (limit <= 0) {
      return Future.value(const []);
    }
    final active =
        _expenses.values.where((expense) => !expense.deleted).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return Future.value(active.take(limit).toList());
  }
}

/// Fake, in-memory implementation of [BudgetContract] for local development
/// and testing.
///
/// Intended as a drop-in stand-in to be swapped for a real Drift-backed
/// implementation later without changing any code that depends on
/// [BudgetContract].
class FakeBudgetRepository implements BudgetContract {
  /// Creates an in-memory [FakeBudgetRepository], optionally seeded with
  /// [initialBudgets].
  FakeBudgetRepository({Iterable<Budget> initialBudgets = const []}) {
    for (final budget in initialBudgets) {
      _budgets[budget.id] = budget;
    }
  }

  final Map<String, Budget> _budgets = {};

  /// Read-only snapshot of all stored records (including soft-deleted ones),
  /// useful for inspection in tests and local debugging.
  List<Budget> get allBudgets => List.unmodifiable(_budgets.values);

  @override
  Future<void> setBudget(Budget budget) {
    _budgets[budget.id] = budget;
    return Future.value();
  }

  @override
  Future<List<Budget>> getBudgetsForMonth(String month) {
    final results = _budgets.values
        .where((budget) => !budget.deleted && budget.month == month)
        .toList();
    return Future.value(results);
  }

  @override
  Future<void> softDeleteBudget(String id) {
    final existing = _budgets[id];
    if (existing != null) {
      _budgets[id] = Budget(
        id: existing.id,
        month: existing.month,
        tagId: existing.tagId,
        limitPaise: existing.limitPaise,
        updatedAt: existing.updatedAt,
        deleted: true,
      );
    }
    return Future.value();
  }
}
