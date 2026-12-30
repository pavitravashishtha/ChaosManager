import 'package:chaos_manager/features/expenses/logic/recurring_bills.dart';
import 'package:flutter_test/flutter_test.dart';

RecurringBill _bill({
  String id = 'bill-1',
  String name = 'Netflix',
  int amountPaise = 64900,
  String? tagId = 'tag-subs',
  required BillFrequency frequency,
  required DateTime anchorDate,
  int reminderDaysBefore = 1,
  DateTime? lastGeneratedDate,
  bool deleted = false,
}) {
  return RecurringBill(
    id: id,
    name: name,
    amountPaise: amountPaise,
    tagId: tagId,
    frequency: frequency,
    anchorDate: anchorDate,
    reminderDaysBefore: reminderDaysBefore,
    lastGeneratedDate: lastGeneratedDate,
    updatedAt: DateTime.utc(2026, 12, 1),
    deleted: deleted,
  );
}

void main() {
  group('nextDueDate', () {
    test('computes normal occurrences for daily, weekly, monthly, and yearly', () {
      final daily = _bill(
        frequency: BillFrequency.daily,
        anchorDate: DateTime(2026, 12, 1),
      );
      expect(
        nextDueDate(daily, onOrAfter: DateTime(2026, 12, 10)),
        DateTime(2026, 12, 10),
      );

      final weekly = _bill(
        frequency: BillFrequency.weekly,
        anchorDate: DateTime(2026, 12, 1),
      );
      expect(
        nextDueDate(weekly, onOrAfter: DateTime(2026, 12, 8)),
        DateTime(2026, 12, 8),
      );
      expect(
        nextDueDate(weekly, onOrAfter: DateTime(2026, 12, 9)),
        DateTime(2026, 12, 15),
      );

      final monthly = _bill(
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 10, 15),
      );
      expect(
        nextDueDate(monthly, onOrAfter: DateTime(2026, 12, 15)),
        DateTime(2026, 12, 15),
      );
      expect(
        nextDueDate(monthly, onOrAfter: DateTime(2026, 12, 16)),
        DateTime(2027, 1, 15),
      );

      final yearly = _bill(
        frequency: BillFrequency.yearly,
        anchorDate: DateTime(2025, 5, 10),
      );
      expect(
        nextDueDate(yearly, onOrAfter: DateTime(2026, 1, 1)),
        DateTime(2026, 5, 10),
      );
      expect(
        nextDueDate(yearly, onOrAfter: DateTime(2026, 5, 11)),
        DateTime(2027, 5, 10),
      );

      // Anchor date itself counts if onOrAfter is on or before it.
      expect(
        nextDueDate(monthly, onOrAfter: DateTime(2026, 9, 1)),
        DateTime(2026, 10, 15),
      );
    });

    test('clamps monthly due date when anchor is 31st and month is shorter', () {
      final monthly31 = _bill(
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 1, 31),
      );

      // Feb 2026 (28 days)
      expect(
        nextDueDate(monthly31, onOrAfter: DateTime(2026, 2, 1)),
        DateTime(2026, 2, 28),
      );
      // Apr 2026 (30 days)
      expect(
        nextDueDate(monthly31, onOrAfter: DateTime(2026, 4, 1)),
        DateTime(2026, 4, 30),
      );
      // May 2026 returns to the 31st
      expect(
        nextDueDate(monthly31, onOrAfter: DateTime(2026, 5, 1)),
        DateTime(2026, 5, 31),
      );
    });

    test('clamps yearly Feb 29 anchor to Feb 28 in non-leap years', () {
      final leapYearly = _bill(
        frequency: BillFrequency.yearly,
        anchorDate: DateTime(2024, 2, 29),
      );

      // 2026 is not a leap year -> Feb 28
      expect(
        nextDueDate(leapYearly, onOrAfter: DateTime(2026, 1, 15)),
        DateTime(2026, 2, 28),
      );
      // After Feb 28, 2026 -> Feb 28, 2027
      expect(
        nextDueDate(leapYearly, onOrAfter: DateTime(2026, 3, 1)),
        DateTime(2027, 2, 28),
      );
      // Leap year 2028 -> Feb 29
      expect(
        nextDueDate(leapYearly, onOrAfter: DateTime(2028, 1, 1)),
        DateTime(2028, 2, 29),
      );
    });
  });

  group('isDueWithin', () {
    test('returns true when due today or in N days, and false past window', () {
      final bill = _bill(
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 12, 15),
      );

      // Due today (from == Dec 15)
      expect(
        isDueWithin(bill, from: DateTime(2026, 12, 15), days: 0),
        isTrue,
      );
      // Due in exactly N days (from Dec 10, days = 5 -> Dec 15)
      expect(
        isDueWithin(bill, from: DateTime(2026, 12, 10), days: 5),
        isTrue,
      );
      // Outside window (from Dec 10, days = 4 -> window ends Dec 14)
      expect(
        isDueWithin(bill, from: DateTime(2026, 12, 10), days: 4),
        isFalse,
      );
    });
  });

  group('billsDueWithin', () {
    test('excludes deleted bills and sorts by next due date ascending', () {
      final bills = [
        _bill(
          id: 'due-dec15',
          name: 'Rent',
          frequency: BillFrequency.monthly,
          anchorDate: DateTime(2026, 12, 15),
        ),
        _bill(
          id: 'deleted-dec11',
          name: 'Old Gym',
          frequency: BillFrequency.monthly,
          anchorDate: DateTime(2026, 12, 11),
          deleted: true,
        ),
        _bill(
          id: 'due-dec10',
          name: 'Jio',
          frequency: BillFrequency.monthly,
          anchorDate: DateTime(2026, 12, 10),
        ),
        _bill(
          id: 'due-dec12',
          name: 'Netflix',
          frequency: BillFrequency.monthly,
          anchorDate: DateTime(2026, 12, 12),
        ),
        _bill(
          id: 'too-far',
          name: 'Insurance',
          frequency: BillFrequency.monthly,
          anchorDate: DateTime(2026, 12, 25),
        ),
      ];

      final dueSoon = billsDueWithin(
        bills,
        from: DateTime(2026, 12, 10),
        days: 5,
      );

      expect(dueSoon.map((b) => b.id).toList(), [
        'due-dec10',
        'due-dec12',
        'due-dec15',
      ]);
    });
  });

  group('shouldRemind', () {
    test('is true only when today is exactly reminderDaysBefore days before due date', () {
      final bill = _bill(
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 12, 15),
        reminderDaysBefore: 1,
      );

      // One day too early (2 days before Dec 15)
      expect(shouldRemind(bill, today: DateTime(2026, 12, 13)), isFalse);
      // Exactly 1 day before Dec 15
      expect(shouldRemind(bill, today: DateTime(2026, 12, 14)), isTrue);
      // One day too late (on due date Dec 15 -> 0 days before)
      expect(shouldRemind(bill, today: DateTime(2026, 12, 15)), isFalse);
    });
  });

  group('expenseForDueBill', () {
    test('returns fixed Expense when due today and not yet generated', () {
      final bill = _bill(
        name: 'Rent',
        amountPaise: 1500000,
        tagId: 'tag-rent',
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 12, 1),
      );

      final today = DateTime(2026, 12, 1, 9, 30);
      final expense = expenseForDueBill(bill, today: today);

      expect(expense, isNotNull);
      expect(expense!.id, isNotEmpty);
      expect(expense.amountPaise, 1500000);
      expect(expense.tagId, 'tag-rent');
      expect(expense.date, DateTime(2026, 12, 1));
      expect(expense.note, 'Auto: Rent');
      expect(expense.isFixedCost, isTrue);
      expect(expense.updatedAt.isUtc, isTrue);
      expect(expense.deleted, isFalse);
    });

    test('returns null when due today but already generated today', () {
      final bill = _bill(
        name: 'Rent',
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 12, 1),
        lastGeneratedDate: DateTime(2026, 12, 1, 8),
      );

      expect(expenseForDueBill(bill, today: DateTime(2026, 12, 1)), isNull);
    });

    test('returns null when not due today', () {
      final bill = _bill(
        name: 'Rent',
        frequency: BillFrequency.monthly,
        anchorDate: DateTime(2026, 12, 15),
      );

      expect(expenseForDueBill(bill, today: DateTime(2026, 12, 14)), isNull);
    });
  });
}
