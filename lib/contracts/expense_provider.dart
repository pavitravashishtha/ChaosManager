import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'expense_contract.dart';

/// Features read expenses through this provider.
/// Must be overridden in `main.dart` (or in tests).
final expenseContractProvider = Provider<ExpenseContract>(
  (ref) => throw UnimplementedError(
    'expenseContractProvider must be overridden in ProviderScope',
  ),
);

/// Features read budgets through this provider.
/// Must be overridden in `main.dart` (or in tests).
final budgetContractProvider = Provider<BudgetContract>(
  (ref) => throw UnimplementedError(
    'budgetContractProvider must be overridden in ProviderScope',
  ),
);
