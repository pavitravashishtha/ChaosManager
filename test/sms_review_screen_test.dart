import 'package:chaos_manager/features/expenses/logic/expenses_providers.dart';
import 'package:chaos_manager/features/expenses/repository/fake_expense_repository.dart';
import 'package:chaos_manager/features/expenses/sms/sms_inbox_reader.dart';
import 'package:chaos_manager/features/expenses/sms/sms_review_queue.dart';
import 'package:chaos_manager/features/expenses/sms/sms_review_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _StubSmsInboxReader implements SmsInboxReader {
  _StubSmsInboxReader({this.messages = const [], this.error});

  final List<RawSmsMessage> messages;
  final Object? error;

  @override
  Future<List<RawSmsMessage>> readInbox({DateTime? since}) async {
    if (error != null) {
      throw error!;
    }
    return messages;
  }
}

Widget _buildTestApp({
  required SmsInboxReader reader,
  FakeExpenseRepository? expenseRepo,
  FakeReviewedSmsContract? reviewedRepo,
}) {
  return ProviderScope(
    overrides: [
      smsInboxReaderProvider.overrideWithValue(reader),
      expenseRepositoryProvider.overrideWithValue(
        expenseRepo ?? FakeExpenseRepository(),
      ),
      reviewedSmsRepositoryProvider.overrideWithValue(
        reviewedRepo ?? FakeReviewedSmsContract(),
      ),
    ],
    child: const MaterialApp(home: SmsReviewScreen()),
  );
}

void main() {
  group('SmsReviewScreen', () {
    testWidgets('renders empty state when the review queue is empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildTestApp(reader: _StubSmsInboxReader()),
      );
      await tester.pumpAndSettle();

      expect(find.text('No new transactions to review.'), findsOneWidget);
    });

    testWidgets('renders a single pending item with formatted amount and merchant', (
      tester,
    ) async {
      final reader = _StubSmsInboxReader(
        messages: [
          RawSmsMessage(
            sender: 'AD-SBIUPI',
            body:
                'Dear Customer, Rs.450.00 debited from a/c XX1234 on 15-Nov-25 transfer to SWIGGY. -SBI',
            timestamp: DateTime.utc(2025, 11, 15, 10, 0),
          ),
        ],
      );

      await tester.pumpWidget(_buildTestApp(reader: reader));
      await tester.pumpAndSettle();

      expect(find.text('₹450.00'), findsOneWidget);
      expect(find.text('SWIGGY'), findsOneWidget);
      expect(find.text('2025-11-15'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Approve'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Edit'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Skip'), findsOneWidget);
    });

    testWidgets('shows manual entry guidance when SMS permission is denied', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildTestApp(
          reader: _StubSmsInboxReader(
            error: const SmsPermissionDeniedException(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'SMS permission was denied. You can still enter transactions manually.',
        ),
        findsOneWidget,
      );
    });
  });
}
