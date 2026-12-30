import 'package:chaos_manager/features/expenses/contracts/expense_contract.dart';
import 'package:chaos_manager/features/expenses/logic/repeat_shortcuts.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense({
  required String id,
  required int amountPaise,
  String? tagId,
  required DateTime updatedAt,
  bool deleted = false,
}) {
  return Expense(
    id: id,
    amountPaise: amountPaise,
    tagId: tagId,
    date: DateTime(2026, 12, 15),
    updatedAt: updatedAt,
    deleted: deleted,
  );
}

void main() {
  group('getRepeatShortcuts', () {
    test(
      'ranks distinct pairs by recency then frequency without duplicates',
      () {
        final t1 = DateTime.utc(2026, 12, 10, 9);
        final t2 = DateTime.utc(2026, 12, 12, 9);
        final t3 = DateTime.utc(2026, 12, 14, 9);

        final expenses = [
          // Pair A: latest at t3, count 1
          _expense(id: '1', amountPaise: 5000, tagId: 'coffee', updatedAt: t3),
          // Pair B: latest at t2, count 3 (beats Pair C at same t2)
          _expense(id: '2', amountPaise: 15000, tagId: 'lunch', updatedAt: t1),
          _expense(id: '3', amountPaise: 15000, tagId: 'lunch', updatedAt: t2),
          _expense(id: '4', amountPaise: 15000, tagId: 'lunch', updatedAt: t2),
          // Pair C: latest at t2, count 1
          _expense(id: '5', amountPaise: 2500, tagId: null, updatedAt: t2),
          // Pair D: latest at t1, count 2
          _expense(id: '6', amountPaise: 8000, tagId: 'metro', updatedAt: t1),
          _expense(id: '7', amountPaise: 8000, tagId: 'metro', updatedAt: t1),
        ];

        final shortcuts = getRepeatShortcuts(expenses);

        expect(shortcuts, [
          (amountPaise: 5000, tagId: 'coffee'),
          (amountPaise: 15000, tagId: 'lunch'),
          (amountPaise: 2500, tagId: null),
          (amountPaise: 8000, tagId: 'metro'),
        ]);
      },
    );

    test(
      'a pair used once very recently outranks a pair used many times long ago',
      () {
        final oldTime = DateTime.utc(2026, 12, 1);
        final recentTime = DateTime.utc(2026, 12, 20);

        final expenses = [
          for (var i = 0; i < 6; i++)
            _expense(
              id: 'old-$i',
              amountPaise: 10000,
              tagId: 'lunch',
              updatedAt: oldTime,
            ),
          _expense(
            id: 'recent-1',
            amountPaise: 4500,
            tagId: 'snacks',
            updatedAt: recentTime,
          ),
        ];

        final shortcuts = getRepeatShortcuts(expenses);

        expect(shortcuts, [
          (amountPaise: 4500, tagId: 'snacks'),
          (amountPaise: 10000, tagId: 'lunch'),
        ]);
      },
    );

    test(
      'excludes deleted expenses from both ranking and frequency counts',
      () {
        final tOld = DateTime.utc(2026, 12, 1);
        final tTie = DateTime.utc(2026, 12, 10);
        final tVeryRecent = DateTime.utc(2026, 12, 25);

        final expenses = [
          // Only-deleted pair must not appear at all.
          _expense(
            id: 'del-only',
            amountPaise: 99900,
            tagId: 'ghost',
            updatedAt: tVeryRecent,
            deleted: true,
          ),
          // Pair A has 1 active + 3 deleted (latest deleted is newer, must be ignored).
          _expense(
            id: 'a-active',
            amountPaise: 12000,
            tagId: 'food',
            updatedAt: tTie,
          ),
          _expense(
            id: 'a-del-1',
            amountPaise: 12000,
            tagId: 'food',
            updatedAt: tVeryRecent,
            deleted: true,
          ),
          _expense(
            id: 'a-del-2',
            amountPaise: 12000,
            tagId: 'food',
            updatedAt: tOld,
            deleted: true,
          ),
          // Pair B has 2 active at tTie -> wins the tiebreaker over Pair A (count 1).
          _expense(
            id: 'b-1',
            amountPaise: 3000,
            tagId: 'tea',
            updatedAt: tTie,
          ),
          _expense(
            id: 'b-2',
            amountPaise: 3000,
            tagId: 'tea',
            updatedAt: tTie,
          ),
        ];

        final shortcuts = getRepeatShortcuts(expenses);

        expect(shortcuts, [
          (amountPaise: 3000, tagId: 'tea'),
          (amountPaise: 12000, tagId: 'food'),
        ]);
      },
    );

    test('returns an empty list for empty input', () {
      expect(getRepeatShortcuts(const []), isEmpty);
    });

    test('returns all pairs without padding when fewer than limit', () {
      final expenses = [
        _expense(
          id: '1',
          amountPaise: 5000,
          tagId: 'coffee',
          updatedAt: DateTime.utc(2026, 12, 2),
        ),
        _expense(
          id: '2',
          amountPaise: 10000,
          tagId: 'lunch',
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      ];

      final shortcuts = getRepeatShortcuts(expenses, limit: 5);

      expect(shortcuts, hasLength(2));
      expect(shortcuts, [
        (amountPaise: 5000, tagId: 'coffee'),
        (amountPaise: 10000, tagId: 'lunch'),
      ]);
    });

    test('truncates output to limit when more distinct pairs exist', () {
      final expenses = [
        for (var i = 1; i <= 8; i++)
          _expense(
            id: 'e-$i',
            amountPaise: i * 1000,
            tagId: 'tag-$i',
            updatedAt: DateTime.utc(2026, 12, i),
          ),
      ];

      final shortcuts = getRepeatShortcuts(expenses, limit: 3);

      expect(shortcuts, [
        (amountPaise: 8000, tagId: 'tag-8'),
        (amountPaise: 7000, tagId: 'tag-7'),
        (amountPaise: 6000, tagId: 'tag-6'),
      ]);
    });
  });
}
