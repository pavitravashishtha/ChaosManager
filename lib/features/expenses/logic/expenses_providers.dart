import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:planner/contracts/expense_contract.dart';
import 'package:planner/contracts/expense_provider.dart';
import 'package:uuid/uuid.dart';

import 'repeat_shortcuts.dart';

/// A selectable tag option (id and display name) for expense entry.
typedef ExpenseTagOption = ({String id, String name});

/// A selectable payment method option (stored value and UI label).
typedef ExpensePaymentMethodOption = ({String value, String label});

/// A repeat shortcut item ready for UI display and one-tap re-entry.
typedef RepeatShortcutItem = ({int amountPaise, String? tagId});

/// Hardcoded sample tags for local development until the shared Tags provider
/// is integrated.
const List<ExpenseTagOption> sampleExpenseTags = [
  (id: 'tag-food', name: 'Food'),
  (id: 'tag-travel', name: 'Travel'),
  (id: 'tag-coffee', name: 'Coffee'),
  (id: 'tag-groceries', name: 'Groceries'),
  (id: 'tag-other', name: 'Other'),
];

/// Standard payment methods matching [Expense.paymentMethod].
const List<ExpensePaymentMethodOption> expensePaymentMethods = [
  (value: 'cash', label: 'Cash'),
  (value: 'UPI', label: 'UPI'),
  (value: 'card', label: 'Card'),
  (value: 'other', label: 'Other'),
];

/// Resolves a human-readable tag name for [tagId], or `'Untagged'` if absent.
String resolveExpenseTagName(
  String? tagId, [
  List<ExpenseTagOption> tags = sampleExpenseTags,
]) {
  if (tagId == null || tagId.isEmpty) {
    return 'Untagged';
  }
  for (final tag in tags) {
    if (tag.id == tagId) {
      return tag.name;
    }
  }
  return tagId;
}

/// Formats a [DateTime] as `YYYY-MM-DD` for list subtitles.
String formatExpenseDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Provides selectable tags for quick expense entry.
final expenseTagsProvider = Provider<List<ExpenseTagOption>>((ref) {
  return sampleExpenseTags;
});

/// Immutable view state for [ExpensesController].
class ExpensesEntryState {
  /// Creates an [ExpensesEntryState].
  const ExpensesEntryState({
    required this.recentExpenses,
    required this.repeatShortcuts,
  });

  /// Non-deleted recent expenses ordered most recent first.
  final List<Expense> recentExpenses;

  /// Top repeat `(amountPaise, tagId)` shortcuts derived from recent expenses.
  final List<RepeatShortcutItem> repeatShortcuts;
}

/// Coordinates loading, saving, repeating, and soft-deleting expenses.
class ExpensesController extends AsyncNotifier<ExpensesEntryState> {
  static const Uuid _uuid = Uuid();

  @override
  FutureOr<ExpensesEntryState> build() {
    ref.watch(expenseContractProvider);
    return _loadState();
  }

  Future<ExpensesEntryState> _loadState() async {
    final repo = ref.read(expenseContractProvider);
    final recent = await repo.getRecentExpenses(limit: 100);
    final shortcuts = getRepeatShortcuts(recent, limit: 5);
    return ExpensesEntryState(
      recentExpenses: recent,
      repeatShortcuts: shortcuts,
    );
  }

  /// Adds a new expense with today's local date and refreshes the state.
  Future<void> addExpense({
    required int amountPaise,
    String? tagId,
    String? paymentMethod,
  }) async {
    final now = DateTime.now();
    final expense = Expense(
      id: _uuid.v4(),
      amountPaise: amountPaise,
      tagId: tagId,
      date: DateTime(now.year, now.month, now.day),
      note: null,
      paymentMethod: paymentMethod,
      isFixedCost: false,
      updatedAt: now.toUtc(),
      deleted: false,
    );

    final repo = ref.read(expenseContractProvider);
    await repo.addExpense(expense);
    state = AsyncData(await _loadState());
  }

  /// Soft-deletes the expense with [id] and refreshes the state.
  Future<void> softDeleteExpense(String id) async {
    final repo = ref.read(expenseContractProvider);
    await repo.softDeleteExpense(id);
    state = AsyncData(await _loadState());
  }
}

/// Riverpod [AsyncNotifierProvider] backing the expenses entry screen.
final expensesControllerProvider =
    AsyncNotifierProvider<ExpensesController, ExpensesEntryState>(
      ExpensesController.new,
    );
