import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/expenses/expenses_screen.dart';

void main() {
  runApp(
    const ProviderScope(
      child: MaterialApp(
        title: 'ChaosManager Expenses (Dev)',
        home: ExpensesScreen(),
      ),
    ),
  );
}
