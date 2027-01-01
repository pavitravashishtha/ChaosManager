import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:planner/contracts/expense_provider.dart';
import 'package:planner/features/expenses/repository/fake_expense_repository.dart';

import 'app/app.dart';
import 'contracts/task_provider.dart';
import 'data/database_provider.dart';
import 'features/tasks/drift_tasks.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        taskContractProvider.overrideWith(
          (ref) => DriftTasks(ref.watch(databaseProvider)),
        ),
        expenseContractProvider.overrideWithValue(FakeExpenseRepository()),
        budgetContractProvider.overrideWithValue(FakeBudgetRepository()),
      ],
      child: const PlannerApp(),
    ),
  );
}
