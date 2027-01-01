import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:planner/contracts/expense_contract.dart';
import 'package:planner/contracts/expense_provider.dart';

import '../logic/amount_parser.dart';
import '../logic/expenses_providers.dart';
import '../logic/settings_logic.dart';
import 'sms_inbox_reader.dart';
import 'sms_review_queue.dart';

/// Provides the [SmsInboxReader] implementation for the SMS review flow.
///
/// Uses [FakeSmsInboxReader] by default so the review screen is runnable and
/// testable without a physical Android device; swap to [AndroidSmsInboxReader]
/// here when wiring device inbox scanning.
final smsInboxReaderProvider = Provider<SmsInboxReader>((ref) {
  return FakeSmsInboxReader();
});

/// Provides the [ReviewedSmsContract] persistence store for tracking
/// approved and skipped SMS messages.
///
/// Uses [FakeReviewedSmsContract] for local development; replace with a real
/// persisted implementation later without changing the screen.
final reviewedSmsRepositoryProvider = Provider<ReviewedSmsContract>((ref) {
  return FakeReviewedSmsContract();
});

/// Coordinates loading pending SMS transaction drafts and applying approve,
/// edit-then-approve, and skip actions.
class SmsReviewController extends AsyncNotifier<List<SmsReviewItem>> {
  @override
  FutureOr<List<SmsReviewItem>> build() async {
    final reader = ref.read(smsInboxReaderProvider);
    final reviewedRepo = ref.read(reviewedSmsRepositoryProvider);
    final messages = await reader.readInbox();
    return buildReviewQueue(messages, reviewedRepo);
  }

  /// Approves [item] as-is or with edited [amountPaise], [note], [tagId], and
  /// [isFixedCost], saving the expense before recording the decision so an
  /// approval is never recorded if saving fails.
  Future<void> approveItem(
    SmsReviewItem item, {
    int? amountPaise,
    String? note,
    String? tagId,
    String? paymentMethod,
    bool isFixedCost = false,
  }) async {
    final baseDraft = draftExpenseFrom(
      item,
      tagId: tagId,
      paymentMethod: paymentMethod,
      isFixedCost: isFixedCost,
    );
    final expenseToSave = Expense(
      id: baseDraft.id,
      amountPaise: amountPaise ?? baseDraft.amountPaise,
      tagId: baseDraft.tagId,
      date: baseDraft.date,
      note: note ?? baseDraft.note,
      paymentMethod: baseDraft.paymentMethod,
      isFixedCost: baseDraft.isFixedCost,
      updatedAt: baseDraft.updatedAt,
      deleted: baseDraft.deleted,
    );

    final expenseRepo = ref.read(expenseContractProvider);
    final reviewedRepo = ref.read(reviewedSmsRepositoryProvider);

    await expenseRepo.addExpense(expenseToSave);
    await reviewedRepo.recordDecision(item.key, ReviewDecision.approved);
    ref.invalidate(expensesControllerProvider);
    _removeFromQueue(item.key);
  }

  /// Marks [item] as skipped without creating an expense and removes it from
  /// the visible queue.
  Future<void> skipItem(SmsReviewItem item) async {
    final reviewedRepo = ref.read(reviewedSmsRepositoryProvider);
    await reviewedRepo.recordDecision(item.key, ReviewDecision.skipped);
    _removeFromQueue(item.key);
  }

  void _removeFromQueue(SmsReviewKey key) {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    state = AsyncData(
      current.where((entry) => entry.key != key).toList(growable: false),
    );
  }
}

/// Riverpod [AsyncNotifierProvider] backing [SmsReviewScreen].
final smsReviewQueueProvider =
    AsyncNotifierProvider<SmsReviewController, List<SmsReviewItem>>(
      SmsReviewController.new,
    );

String _itemDisplayLabel(SmsReviewItem item) {
  final merchant = item.parsed.merchant?.trim();
  if (merchant != null && merchant.isNotEmpty) {
    return merchant;
  }
  final rawText = item.parsed.rawText;
  return rawText.length <= 60 ? rawText : '${rawText.substring(0, 60)}...';
}

String _formatPaiseForInput(int amountPaise) {
  final whole = amountPaise ~/ 100;
  final frac = amountPaise % 100;
  if (frac == 0) {
    return '$whole';
  }
  return '$whole.${frac.toString().padLeft(2, '0')}';
}

/// Plain Material screen for reviewing, editing, approving, or skipping
/// transaction drafts extracted from SMS messages.
class SmsReviewScreen extends ConsumerStatefulWidget {
  /// Creates an [SmsReviewScreen].
  const SmsReviewScreen({super.key});

  @override
  ConsumerState<SmsReviewScreen> createState() => _SmsReviewScreenState();
}

class _SmsReviewScreenState extends ConsumerState<SmsReviewScreen> {
  final Set<SmsReviewKey> _busyKeys = {};

  Future<void> _onApprovePressed(SmsReviewItem item) async {
    setState(() => _busyKeys.add(item.key));
    try {
      await ref.read(smsReviewQueueProvider.notifier).approveItem(item);
    } finally {
      if (mounted) {
        setState(() => _busyKeys.remove(item.key));
      }
    }
  }

  Future<void> _onSkipPressed(SmsReviewItem item) async {
    setState(() => _busyKeys.add(item.key));
    try {
      await ref.read(smsReviewQueueProvider.notifier).skipItem(item);
    } finally {
      if (mounted) {
        setState(() => _busyKeys.remove(item.key));
      }
    }
  }

  Future<void> _onEditPressed(SmsReviewItem item) async {
    final tags = ref.read(expenseTagsProvider);
    final result = await showModalBottomSheet<_EditedSmsDraft>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _EditSmsDraftSheet(
        item: item,
        tags: tags,
      ),
    );
    if (result == null || !mounted) {
      return;
    }

    setState(() => _busyKeys.add(item.key));
    try {
      await ref.read(smsReviewQueueProvider.notifier).approveItem(
            item,
            amountPaise: result.amountPaise,
            note: result.note,
            tagId: result.tagId,
            paymentMethod: result.paymentMethod,
            isFixedCost: result.isFixedCost,
          );
    } finally {
      if (mounted) {
        setState(() => _busyKeys.remove(item.key));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(smsReviewQueueProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Review SMS Transactions')),
      body: queueAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) {
          if (error is SmsPermissionDeniedException) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'SMS permission was denied. You can still enter transactions manually.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Error: $error', textAlign: TextAlign.center),
            ),
          );
        },
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text('No new transactions to review.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final isBusy = _busyKeys.contains(item.key);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        formatPaise(
                          item.parsed.amountPaise,
                          currencySymbol: '₹',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(_itemDisplayLabel(item)),
                      const SizedBox(height: 4),
                      Text(
                        item.parsed.paymentMethod == null
                            ? formatExpenseDate(item.key.timestamp)
                            : '${formatExpenseDate(item.key.timestamp)} · ${item.parsed.paymentMethod}',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton(
                            onPressed: isBusy
                                ? null
                                : () => _onApprovePressed(item),
                            child: const Text('Approve'),
                          ),
                          OutlinedButton(
                            onPressed: isBusy
                                ? null
                                : () => _onEditPressed(item),
                            child: const Text('Edit'),
                          ),
                          TextButton(
                            onPressed: isBusy
                                ? null
                                : () => _onSkipPressed(item),
                            child: const Text('Skip'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

typedef _EditedSmsDraft = ({
  int amountPaise,
  String? note,
  String? tagId,
  String? paymentMethod,
  bool isFixedCost,
});

class _EditSmsDraftSheet extends StatefulWidget {
  const _EditSmsDraftSheet({
    required this.item,
    required this.tags,
  });

  final SmsReviewItem item;
  final List<ExpenseTagOption> tags;

  @override
  State<_EditSmsDraftSheet> createState() => _EditSmsDraftSheetState();
}

class _EditSmsDraftSheetState extends State<_EditSmsDraftSheet> {
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  String? _selectedTagId;
  late String? _selectedPaymentMethod;
  bool _isFixedCost = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: _formatPaiseForInput(widget.item.parsed.amountPaise),
    );
    _noteController = TextEditingController(
      text: _itemDisplayLabel(widget.item),
    );
    _selectedPaymentMethod = widget.item.parsed.paymentMethod;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onSubmit() {
    final parsed = parseRupeesToPaise(_amountController.text);
    if (parsed.error != null || parsed.paise == null) {
      setState(() => _errorText = parsed.error);
      return;
    }

    final trimmedNote = _noteController.text.trim();
    Navigator.of(context).pop<_EditedSmsDraft>((
      amountPaise: parsed.paise!,
      note: trimmedNote.isEmpty ? null : trimmedNote,
      tagId: _selectedTagId,
      paymentMethod: _selectedPaymentMethod,
      isFixedCost: _isFixedCost,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit & Approve',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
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
                  setState(() => _errorText = null);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Note'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in widget.tags)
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
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fixed cost'),
              value: _isFixedCost,
              onChanged: (value) {
                setState(() => _isFixedCost = value);
              },
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _onSubmit,
              child: const Text('Save & Approve'),
            ),
          ],
        ),
      ),
    );
  }
}
