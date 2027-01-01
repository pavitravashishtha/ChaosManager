import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:planner/contracts/expense_contract.dart';
import 'logic/amount_parser.dart';
import 'logic/expenses_providers.dart';

/// Quick-entry screen for logging expenses, tapping repeat shortcuts, and
/// reviewing or soft-deleting recent expenses.
class ExpensesScreen extends ConsumerStatefulWidget {
  /// Creates an [ExpensesScreen].
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  final TextEditingController _amountController = TextEditingController();
  String? _selectedTagId;
  String? _selectedPaymentMethod;
  String? _errorText;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _onSavePressed() async {
    final parsed = parseRupeesToPaise(_amountController.text);
    if (parsed.error != null || parsed.paise == null) {
      setState(() {
        _errorText = parsed.error;
      });
      return;
    }

    setState(() {
      _errorText = null;
      _isSaving = true;
    });

    try {
      await ref
          .read(expensesControllerProvider.notifier)
          .addExpense(
            amountPaise: parsed.paise!,
            tagId: _selectedTagId,
            paymentMethod: _selectedPaymentMethod,
          );
      if (!mounted) {
        return;
      }
      _amountController.clear();
      setState(() {
        _selectedTagId = null;
        _selectedPaymentMethod = null;
        _errorText = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _onRepeatPressed(RepeatShortcutItem shortcut) async {
    await ref
        .read(expensesControllerProvider.notifier)
        .addExpense(amountPaise: shortcut.amountPaise, tagId: shortcut.tagId);
  }

  Future<void> _onDeletePressed(String expenseId) async {
    await ref
        .read(expensesControllerProvider.notifier)
        .softDeleteExpense(expenseId);
  }

  @override
  Widget build(BuildContext context) {
    final tags = ref.watch(expenseTagsProvider);
    final entryAsync = ref.watch(expensesControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                errorText: _errorText,
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() {
                    _errorText = null;
                  });
                }
              },
              onSubmitted: (_) => _onSavePressed(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in tags)
                  ChoiceChip(
                    label: Text(tag.name),
                    selected: _selectedTagId == tag.id,
                    onSelected: (selected) {
                      setState(() {
                        _selectedTagId = selected ? tag.id : null;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final method in expensePaymentMethods)
                  ChoiceChip(
                    label: Text(method.label),
                    selected: _selectedPaymentMethod == method.value,
                    onSelected: (selected) {
                      setState(() {
                        _selectedPaymentMethod =
                            selected ? method.value : null;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _isSaving ? null : _onSavePressed,
              child: const Text('Save'),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: entryAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(child: Text('Error: $error')),
                data: (data) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (data.repeatShortcuts.isNotEmpty) ...[
                      const Text('Repeat'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final shortcut in data.repeatShortcuts)
                            OutlinedButton(
                              onPressed: () => _onRepeatPressed(shortcut),
                              child: Text(
                                shortcut.tagId == null
                                    ? formatPaiseAsRupees(shortcut.amountPaise)
                                    : '${formatPaiseAsRupees(shortcut.amountPaise)} · ${resolveExpenseTagName(shortcut.tagId, tags)}',
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    const Text('Recent expenses'),
                    const SizedBox(height: 8),
                    Expanded(
                      child: data.recentExpenses.isEmpty
                          ? const Center(child: Text('No expenses yet.'))
                          : ListView.builder(
                              itemCount: data.recentExpenses.length,
                              itemBuilder: (context, index) {
                                final Expense expense =
                                    data.recentExpenses[index];
                                return ListTile(
                                  title: Text(
                                    formatPaiseAsRupees(expense.amountPaise),
                                  ),
                                  subtitle: Text(
                                    expense.paymentMethod == null
                                        ? '${resolveExpenseTagName(expense.tagId, tags)} · ${formatExpenseDate(expense.date)}'
                                        : '${resolveExpenseTagName(expense.tagId, tags)} · ${formatExpenseDate(expense.date)} · ${expense.paymentMethod}',
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    tooltip: 'Delete',
                                    onPressed: () =>
                                        _onDeletePressed(expense.id),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
