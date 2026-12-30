import 'package:chaos_manager/features/expenses/contracts/expense_contract.dart';
import 'package:chaos_manager/features/expenses/logic/expense_csv.dart';
import 'package:flutter_test/flutter_test.dart';

void _expectExpenseEqual(Expense actual, Expense expected) {
  expect(actual.id, expected.id);
  expect(actual.amountPaise, expected.amountPaise);
  expect(actual.tagId, expected.tagId);
  expect(actual.date, expected.date);
  expect(actual.note, expected.note);
  expect(actual.isFixedCost, expected.isFixedCost);
  expect(actual.updatedAt, expected.updatedAt);
  expect(actual.deleted, expected.deleted);
}

void _expectBudgetEqual(Budget actual, Budget expected) {
  expect(actual.id, expected.id);
  expect(actual.month, expected.month);
  expect(actual.tagId, expected.tagId);
  expect(actual.limitPaise, expected.limitPaise);
  expect(actual.updatedAt, expected.updatedAt);
  expect(actual.deleted, expected.deleted);
}

void main() {
  group('expensesToCsv & expensesFromCsv', () {
    test('round-trips a mixed list of expenses including deleted rows', () {
      final original = [
        Expense(
          id: 'exp-1',
          amountPaise: 4950,
          tagId: 'tag-coffee',
          date: DateTime.utc(2026, 12, 10, 8, 30),
          note: 'Cold brew',
          isFixedCost: false,
          updatedAt: DateTime.utc(2026, 12, 10, 8, 31),
          deleted: false,
        ),
        Expense(
          id: 'exp-2',
          amountPaise: 1500000,
          tagId: null,
          date: DateTime.utc(2026, 12, 1),
          note: null,
          isFixedCost: true,
          updatedAt: DateTime.utc(2026, 12, 1, 9),
          deleted: false,
        ),
        Expense(
          id: 'exp-3',
          amountPaise: 12000,
          tagId: 'tag-food',
          date: DateTime.utc(2026, 12, 5),
          note: 'Soft deleted item',
          isFixedCost: false,
          updatedAt: DateTime.utc(2026, 12, 6, 12),
          deleted: true,
        ),
      ];

      final csv = expensesToCsv(original);
      // Tolerates trailing blank line too.
      final parsed = expensesFromCsv('$csv\n\n');

      expect(parsed, hasLength(original.length));
      for (var i = 0; i < original.length; i++) {
        _expectExpenseEqual(parsed[i], original[i]);
      }
    });

    test('round-trips note fields containing commas, double quotes, and newlines', () {
      final original = [
        Expense(
          id: 'exp-comma',
          amountPaise: 2500,
          tagId: 'tag-food',
          date: DateTime.utc(2026, 12, 11),
          note: 'Tea, samosa, and chutney',
          isFixedCost: false,
          updatedAt: DateTime.utc(2026, 12, 11, 10),
        ),
        Expense(
          id: 'exp-quote',
          amountPaise: 5000,
          tagId: 'tag-other',
          date: DateTime.utc(2026, 12, 12),
          note: 'Paid for "special" order',
          isFixedCost: false,
          updatedAt: DateTime.utc(2026, 12, 12, 10),
        ),
        Expense(
          id: 'exp-newline',
          amountPaise: 7500,
          tagId: null,
          date: DateTime.utc(2026, 12, 13),
          note: 'Line one\nLine two, "quoted"',
          isFixedCost: true,
          updatedAt: DateTime.utc(2026, 12, 13, 10),
        ),
      ];

      final csv = expensesToCsv(original);
      final parsed = expensesFromCsv(csv);

      expect(parsed, hasLength(3));
      for (var i = 0; i < original.length; i++) {
        _expectExpenseEqual(parsed[i], original[i]);
      }
    });

    test('round-trips empty list as header row only', () {
      final csv = expensesToCsv(const []);
      expect(
        csv,
        'id,amountPaise,tagId,date,note,isFixedCost,updatedAt,deleted',
      );
      expect(expensesFromCsv(csv), isEmpty);
      expect(expensesFromCsv('$csv\n'), isEmpty);
    });

    test('throws FormatException with row number on invalid expense CSV rows', () {
      const header =
          'id,amountPaise,tagId,date,note,isFixedCost,updatedAt,deleted';

      // Wrong field count on row 2
      expect(
        () => expensesFromCsv('$header\nexp-1,1000,tag-food'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Row 2'), contains('8')),
          ),
        ),
      );

      // Garbage amountPaise on row 3
      expect(
        () => expensesFromCsv(
          '$header\n'
          'exp-1,1000,tag-food,2026-12-01T00:00:00.000Z,,false,2026-12-01T00:00:00.000Z,false\n'
          'exp-2,not-a-number,tag-food,2026-12-02T00:00:00.000Z,,false,2026-12-02T00:00:00.000Z,false',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Row 3'), contains('amountPaise')),
          ),
        ),
      );

      // Garbage date on row 2
      expect(
        () => expensesFromCsv(
          '$header\n'
          'exp-1,1000,tag-food,not-a-date,,false,2026-12-01T00:00:00.000Z,false',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Row 2'), contains('date')),
          ),
        ),
      );
    });
  });

  group('budgetsToCsv & budgetsFromCsv', () {
    test('round-trips budgets with ISO first-of-month date and deleted rows', () {
      final original = [
        Budget(
          id: 'bud-1',
          month: '2026-12',
          tagId: null,
          limitPaise: 3000000,
          updatedAt: DateTime.utc(2026, 12, 1, 9),
          deleted: false,
        ),
        Budget(
          id: 'bud-2',
          month: '2026-12',
          tagId: 'tag-food',
          limitPaise: 500000,
          updatedAt: DateTime.utc(2026, 12, 2, 10),
          deleted: true,
        ),
      ];

      final csv = budgetsToCsv(original);
      expect(csv, contains('2026-12-01T00:00:00.000Z'));

      final parsed = budgetsFromCsv('$csv\n');
      expect(parsed, hasLength(original.length));
      for (var i = 0; i < original.length; i++) {
        _expectBudgetEqual(parsed[i], original[i]);
      }
    });

    test('round-trips empty budget list as header row only', () {
      final csv = budgetsToCsv(const []);
      expect(csv, 'id,month,tagId,limitPaise,updatedAt,deleted');
      expect(budgetsFromCsv(csv), isEmpty);
    });

    test('throws FormatException with row number on invalid budget CSV rows', () {
      const header = 'id,month,tagId,limitPaise,updatedAt,deleted';

      // Wrong field count
      expect(
        () => budgetsFromCsv('$header\nbud-1,2026-12-01T00:00:00.000Z'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Row 2'), contains('6')),
          ),
        ),
      );

      // Garbage limitPaise
      expect(
        () => budgetsFromCsv(
          '$header\n'
          'bud-1,2026-12-01T00:00:00.000Z,,abc,2026-12-01T00:00:00.000Z,false',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Row 2'), contains('limitPaise')),
          ),
        ),
      );

      // Garbage month date
      expect(
        () => budgetsFromCsv(
          '$header\n'
          'bud-1,not-a-month,,50000,2026-12-01T00:00:00.000Z,false',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Row 2'), contains('month')),
          ),
        ),
      );
    });
  });
}
