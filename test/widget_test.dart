import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/app/app.dart';
import 'package:planner/contracts/expense_provider.dart';
import 'package:planner/contracts/fake_tasks.dart';
import 'package:planner/contracts/task_provider.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/database_provider.dart';
import 'package:planner/features/expenses/repository/fake_expense_repository.dart';

void main() {
  testWidgets('app opens with navigation', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            final db = AppDatabase(DatabaseConnection(
              NativeDatabase.memory(),
              closeStreamsSynchronously: true,
            ));
            ref.onDispose(db.close);
            return db;
          }),
          taskContractProvider.overrideWith((ref) => FakeTasks()),
          expenseContractProvider.overrideWith(
            (ref) => FakeExpenseRepository(),
          ),
        ],
        child: const PlannerApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Tasks'), findsWidgets);
    expect(find.text('Habits'), findsWidgets);
    expect(find.text('Expenses'), findsWidgets);

    // Close the app so database streams finish before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
