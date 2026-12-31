import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/contracts/expense_contract.dart';
import 'package:planner/contracts/expense_provider.dart';
import 'package:planner/features/expenses/expenses_screen.dart';
import 'package:planner/features/expenses/repository/fake_expense_repository.dart';

Widget _buildTestApp({FakeExpenseRepository? repo}) {
  return ProviderScope(
    overrides: [
      expenseContractProvider.overrideWithValue(
        repo ?? FakeExpenseRepository(),
      ),
    ],
    child: const MaterialApp(home: ExpensesScreen()),
  );
}

void main() {
  group('ExpensesScreen', () {
    testWidgets('rejects empty, zero, and invalid amounts without saving', (
      tester,
    ) async {
      final repo = FakeExpenseRepository();
      await tester.pumpWidget(_buildTestApp(repo: repo));
      await tester.pumpAndSettle();

      // Empty submission
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pump();
      expect(find.text('Please enter an amount.'), findsOneWidget);
      expect(repo.allExpenses, isEmpty);

      // Zero submission
      await tester.enterText(find.byType(TextField), '0.00');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pump();
      expect(find.text('Amount must be greater than zero.'), findsOneWidget);
      expect(repo.allExpenses, isEmpty);

      // Too many decimals
      await tester.enterText(find.byType(TextField), '12.345');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pump();
      expect(find.text('Enter at most 2 decimal places.'), findsOneWidget);
      expect(repo.allExpenses, isEmpty);

      // Non-numeric
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pump();
      expect(
        find.text('Enter a valid number (e.g. 120 or 49.50).'),
        findsOneWidget,
      );
      expect(repo.allExpenses, isEmpty);
    });

    testWidgets(
      'saves expense with tag, updates repeat & list, and clears the form',
      (tester) async {
        final repo = FakeExpenseRepository();
        await tester.pumpWidget(_buildTestApp(repo: repo));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '49.50');
        await tester.tap(find.widgetWithText(ChoiceChip, 'Coffee'));
        await tester.pump();

        await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
        await tester.pumpAndSettle();

        // Repository saved integer paise with today's date
        expect(repo.allExpenses, hasLength(1));
        final saved = repo.allExpenses.first;
        final now = DateTime.now();
        expect(saved.amountPaise, 4950);
        expect(saved.tagId, 'tag-coffee');
        expect(saved.date, DateTime(now.year, now.month, now.day));
        expect(saved.deleted, isFalse);

        // Recent list and repeat shortcut updated
        expect(find.byType(ListTile), findsOneWidget);
        expect(find.text('₹49.50'), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, '₹49.50 · Coffee'),
          findsOneWidget,
        );

        // Form cleared (amount field empty, tag deselected)
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, isEmpty);
        final coffeeChip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'Coffee'),
        );
        expect(coffeeChip.selected, isFalse);
      },
    );

    testWidgets('saves expense without a tag (tag is optional)', (
      tester,
    ) async {
      await tester.pumpWidget(_buildTestApp());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '100');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pumpAndSettle();

      expect(find.byType(ListTile), findsOneWidget);
      expect(find.text('₹100'), findsWidgets);
      expect(find.textContaining('Untagged'), findsOneWidget);
    });

    testWidgets(
      'tapping a repeat shortcut saves the same amount and tag with today date',
      (tester) async {
        final yesterday = DateTime.now().subtract(const Duration(days: 1));
        final repo = FakeExpenseRepository(
          initialExpenses: [
            Expense(
              id: 'seed-1',
              amountPaise: 15000,
              tagId: 'tag-food',
              date: DateTime(yesterday.year, yesterday.month, yesterday.day),
              updatedAt: DateTime.utc(2026, 12, 29, 12),
            ),
          ],
        );

        await tester.pumpWidget(_buildTestApp(repo: repo));
        await tester.pumpAndSettle();

        final repeatBtn = find.widgetWithText(OutlinedButton, '₹150 · Food');
        expect(repeatBtn, findsOneWidget);

        await tester.tap(repeatBtn);
        await tester.pumpAndSettle();

        expect(repo.allExpenses, hasLength(2));
        expect(find.byType(ListTile), findsNWidgets(2));

        final repeated = repo.allExpenses.firstWhere((e) => e.id != 'seed-1');
        final now = DateTime.now();
        expect(repeated.amountPaise, 15000);
        expect(repeated.tagId, 'tag-food');
        expect(repeated.date, DateTime(now.year, now.month, now.day));
        expect(repeated.deleted, isFalse);
      },
    );

    testWidgets(
      'tapping delete soft-deletes the expense and refreshes list and repeat buttons',
      (tester) async {
        final repo = FakeExpenseRepository(
          initialExpenses: [
            Expense(
              id: 'exp-del-1',
              amountPaise: 7500,
              tagId: 'tag-travel',
              date: DateTime(2026, 12, 30),
              updatedAt: DateTime.utc(2026, 12, 30, 10),
            ),
          ],
        );

        await tester.pumpWidget(_buildTestApp(repo: repo));
        await tester.pumpAndSettle();

        expect(find.byType(ListTile), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, '₹75 · Travel'),
          findsOneWidget,
        );

        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();

        expect(find.byType(ListTile), findsNothing);
        expect(find.text('No expenses yet.'), findsOneWidget);
        expect(
          find.widgetWithText(OutlinedButton, '₹75 · Travel'),
          findsNothing,
        );

        expect(repo.allExpenses, hasLength(1));
        expect(repo.allExpenses.first.deleted, isTrue);
      },
    );

    testWidgets('saves selected payment method and clears chip on save', (
      tester,
    ) async {
      final repo = FakeExpenseRepository();
      await tester.pumpWidget(_buildTestApp(repo: repo));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '250');
      await tester.tap(find.widgetWithText(ChoiceChip, 'UPI'));
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
      await tester.pumpAndSettle();

      expect(repo.allExpenses, hasLength(1));
      expect(repo.allExpenses.single.paymentMethod, 'UPI');
      expect(find.textContaining('UPI'), findsWidgets);

      final upiChip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'UPI'),
      );
      expect(upiChip.selected, isFalse);
    });
  });
}
