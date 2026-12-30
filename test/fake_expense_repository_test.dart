import 'package:chaos_manager/features/expenses/contracts/expense_contract.dart';
import 'package:chaos_manager/features/expenses/repository/fake_expense_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FakeExpenseRepository', () {
    late FakeExpenseRepository repo;

    setUp(() {
      repo = FakeExpenseRepository();
    });

    test('adds and retrieves expenses for a given month', () async {
      final decExpense = Expense(
        id: 'exp-1',
        amountPaise: 25000,
        tagId: 'tag-food',
        date: DateTime(2026, 12, 15),
        note: 'Lunch',
        isFixedCost: false,
        updatedAt: DateTime.utc(2026, 12, 15, 12),
      );
      final novExpense = Expense(
        id: 'exp-2',
        amountPaise: 50000,
        tagId: 'tag-rent',
        date: DateTime(2026, 11, 1),
        isFixedCost: true,
        updatedAt: DateTime.utc(2026, 11, 1, 9),
      );

      await repo.addExpense(decExpense);
      await repo.addExpense(novExpense);

      final decResults = await repo.getExpensesForMonth(2026, 12);
      expect(decResults, hasLength(1));
      expect(decResults.first.id, 'exp-1');
      expect(decResults.first.amountPaise, 25000);
      expect(decResults.first.note, 'Lunch');
    });

    test('edits an existing expense', () async {
      await repo.addExpense(
        Expense(
          id: 'exp-1',
          amountPaise: 10000,
          date: DateTime(2026, 12, 10),
          updatedAt: DateTime.utc(2026, 12, 10, 8),
        ),
      );

      await repo.editExpense(
        Expense(
          id: 'exp-1',
          amountPaise: 15000,
          date: DateTime(2026, 12, 10),
          note: 'Updated',
          updatedAt: DateTime.utc(2026, 12, 10, 9),
        ),
      );

      final results = await repo.getExpensesForMonth(2026, 12);
      expect(results, hasLength(1));
      expect(results.first.amountPaise, 15000);
      expect(results.first.note, 'Updated');
    });

    test(
      'softDeleteExpense marks deleted = true, retains record, and excludes from reads',
      () async {
        await repo.addExpense(
          Expense(
            id: 'exp-1',
            amountPaise: 12000,
            date: DateTime(2026, 12, 5),
            updatedAt: DateTime.utc(2026, 12, 5, 10),
          ),
        );
        await repo.addExpense(
          Expense(
            id: 'exp-2',
            amountPaise: 30000,
            date: DateTime(2026, 12, 6),
            updatedAt: DateTime.utc(2026, 12, 6, 10),
          ),
        );

        await repo.softDeleteExpense('exp-1');

        final monthExpenses = await repo.getExpensesForMonth(2026, 12);
        expect(monthExpenses.map((e) => e.id), ['exp-2']);

        final recentExpenses = await repo.getRecentExpenses();
        expect(recentExpenses.map((e) => e.id), ['exp-2']);

        expect(repo.allExpenses, hasLength(2));
        final deletedRecord = repo.allExpenses.firstWhere(
          (e) => e.id == 'exp-1',
        );
        expect(deletedRecord.deleted, isTrue);
      },
    );

    test(
      'getRecentExpenses sorts by updatedAt descending and applies limit',
      () async {
        await repo.addExpense(
          Expense(
            id: 'oldest',
            amountPaise: 1000,
            date: DateTime(2026, 12, 1),
            updatedAt: DateTime.utc(2026, 12, 1, 10),
          ),
        );
        await repo.addExpense(
          Expense(
            id: 'newest',
            amountPaise: 2000,
            date: DateTime(2026, 12, 2),
            updatedAt: DateTime.utc(2026, 12, 3, 15),
          ),
        );
        await repo.addExpense(
          Expense(
            id: 'middle',
            amountPaise: 3000,
            date: DateTime(2026, 12, 3),
            updatedAt: DateTime.utc(2026, 12, 2, 12),
          ),
        );

        final topTwo = await repo.getRecentExpenses(limit: 2);
        expect(topTwo.map((e) => e.id).toList(), ['newest', 'middle']);
      },
    );
  });

  group('FakeBudgetRepository', () {
    late FakeBudgetRepository repo;

    setUp(() {
      repo = FakeBudgetRepository();
    });

    test('sets, retrieves, and soft-deletes budgets', () async {
      final overall = Budget(
        id: 'bud-1',
        month: '2026-12',
        limitPaise: 5000000,
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final food = Budget(
        id: 'bud-2',
        month: '2026-12',
        tagId: 'tag-food',
        limitPaise: 1500000,
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final jan = Budget(
        id: 'bud-3',
        month: '2027-01',
        limitPaise: 4000000,
        updatedAt: DateTime.utc(2026, 12, 20),
      );

      await repo.setBudget(overall);
      await repo.setBudget(food);
      await repo.setBudget(jan);

      final decBudgets = await repo.getBudgetsForMonth('2026-12');
      expect(decBudgets.map((b) => b.id), containsAll(['bud-1', 'bud-2']));
      expect(decBudgets, hasLength(2));

      await repo.softDeleteBudget('bud-1');

      final afterDelete = await repo.getBudgetsForMonth('2026-12');
      expect(afterDelete.map((b) => b.id), ['bud-2']);

      expect(repo.allBudgets, hasLength(3));
      expect(
        repo.allBudgets.firstWhere((b) => b.id == 'bud-1').deleted,
        isTrue,
      );
    });
  });
}
