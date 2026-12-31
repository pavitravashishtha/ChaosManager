import 'package:chaos_manager/features/expenses/logic/split_bill.dart';
import 'package:flutter_test/flutter_test.dart';

SplitBill _bill({
  required String id,
  String description = 'Shared expense',
  required int totalAmountPaise,
  required String paidByUserId,
  required Map<String, int> sharesPaise,
  bool deleted = false,
}) {
  return SplitBill(
    id: id,
    description: description,
    totalAmountPaise: totalAmountPaise,
    paidByUserId: paidByUserId,
    sharesPaise: sharesPaise,
    date: DateTime(2026, 12, 31),
    updatedAt: DateTime.utc(2026, 12, 31),
    deleted: deleted,
  );
}

void main() {
  const alice = SplitParticipant(id: 'alice', name: 'Alice');
  const bob = SplitParticipant(id: 'bob', name: 'Bob');
  const charlie = SplitParticipant(id: 'charlie', name: 'Charlie');

  group('split_bill', () {
    test('handles two people, one bill, even split', () {
      final balances = netBalances(
        [
          _bill(
            id: 'b1',
            totalAmountPaise: 10000,
            paidByUserId: 'alice',
            sharesPaise: {'alice': 5000, 'bob': 5000},
          ),
        ],
        participants: const [alice, bob],
      );

      expect(balances, {'alice': 5000, 'bob': -5000});
      expect(isBalanced(balances), isTrue);
      expect(simplifyDebts(balances), [
        const Settlement(
          fromUserId: 'bob',
          toUserId: 'alice',
          amountPaise: 5000,
        ),
      ]);
    });

    test('handles three people with uneven shares', () {
      final balances = netBalances(
        [
          _bill(
            id: 'b1',
            totalAmountPaise: 10000,
            paidByUserId: 'alice',
            sharesPaise: {'alice': 5000, 'bob': 3000, 'charlie': 2000},
          ),
        ],
        participants: const [alice, bob, charlie],
      );

      expect(balances, {'alice': 5000, 'bob': -3000, 'charlie': -2000});
      expect(isBalanced(balances), isTrue);
      expect(simplifyDebts(balances), [
        const Settlement(
          fromUserId: 'bob',
          toUserId: 'alice',
          amountPaise: 3000,
        ),
        const Settlement(
          fromUserId: 'charlie',
          toUserId: 'alice',
          amountPaise: 2000,
        ),
      ]);
    });

    test('computes net balances accurately across multiple bills and ignores deleted bills', () {
      final balances = netBalances(
        [
          // Alice pays 9000 split evenly -> A: +6000, B: -3000, C: -3000
          _bill(
            id: 'b1',
            totalAmountPaise: 9000,
            paidByUserId: 'alice',
            sharesPaise: {'alice': 3000, 'bob': 3000, 'charlie': 3000},
          ),
          // Bob pays 6000 for Alice & Bob -> A: -3000, B: +3000
          _bill(
            id: 'b2',
            totalAmountPaise: 6000,
            paidByUserId: 'bob',
            sharesPaise: {'alice': 3000, 'bob': 3000},
          ),
          // Deleted bill must be ignored
          _bill(
            id: 'b-del',
            totalAmountPaise: 50000,
            paidByUserId: 'charlie',
            sharesPaise: {'alice': 25000, 'bob': 25000},
            deleted: true,
          ),
        ],
        participants: const [alice, bob, charlie],
      );

      // Net: Alice +3000, Bob 0, Charlie -3000
      expect(balances, {'alice': 3000, 'bob': 0, 'charlie': -3000});
      expect(isBalanced(balances), isTrue);
      expect(simplifyDebts(balances), [
        const Settlement(
          fromUserId: 'charlie',
          toUserId: 'alice',
          amountPaise: 3000,
        ),
      ]);
    });

    test('simplifies circular debt into minimum transactions', () {
      // Circular chain:
      // 1) Alice owes Bob 30000 (Bob paid 30000 for Alice)
      // 2) Bob owes Charlie 20000 (Charlie paid 20000 for Bob)
      // 3) Charlie owes Alice 5000 (Alice paid 5000 for Charlie)
      final balances = netBalances(
        [
          _bill(
            id: 'c1',
            totalAmountPaise: 30000,
            paidByUserId: 'bob',
            sharesPaise: {'alice': 30000},
          ),
          _bill(
            id: 'c2',
            totalAmountPaise: 20000,
            paidByUserId: 'charlie',
            sharesPaise: {'bob': 20000},
          ),
          _bill(
            id: 'c3',
            totalAmountPaise: 5000,
            paidByUserId: 'alice',
            sharesPaise: {'charlie': 5000},
          ),
        ],
        participants: const [alice, bob, charlie],
      );

      // Net: Alice -25000, Bob +10000, Charlie +15000 -> 2 payments instead of 3.
      expect(balances, {'alice': -25000, 'bob': 10000, 'charlie': 15000});
      expect(isBalanced(balances), isTrue);

      final settlements = simplifyDebts(balances);
      expect(settlements, hasLength(2));
      expect(settlements, [
        const Settlement(
          fromUserId: 'alice',
          toUserId: 'charlie',
          amountPaise: 15000,
        ),
        const Settlement(
          fromUserId: 'alice',
          toUserId: 'bob',
          amountPaise: 10000,
        ),
      ]);

      // When the middle person passes through evenly (A->B 10000, B->C 10000, C->A 5000),
      // 3 raw debts collapse to a single payment (A->C 5000).
      final chainBalances = netBalances(
        [
          _bill(
            id: 'p1',
            totalAmountPaise: 10000,
            paidByUserId: 'bob',
            sharesPaise: {'alice': 10000},
          ),
          _bill(
            id: 'p2',
            totalAmountPaise: 10000,
            paidByUserId: 'charlie',
            sharesPaise: {'bob': 10000},
          ),
          _bill(
            id: 'p3',
            totalAmountPaise: 5000,
            paidByUserId: 'alice',
            sharesPaise: {'charlie': 5000},
          ),
        ],
        participants: const [alice, bob, charlie],
      );
      expect(chainBalances, {'alice': -5000, 'bob': 0, 'charlie': 5000});
      expect(simplifyDebts(chainBalances), [
        const Settlement(
          fromUserId: 'alice',
          toUserId: 'charlie',
          amountPaise: 5000,
        ),
      ]);
    });

    test('isBalanced catches deliberately broken balance maps', () {
      expect(isBalanced({'alice': 500, 'bob': -400}), isFalse);
      expect(isBalanced({'alice': 100, 'bob': 200}), isFalse);
      expect(
        () => simplifyDebts({'alice': 500, 'bob': -400}),
        throwsArgumentError,
      );
    });

    test('credits full amount back when payer paid for others with zero personal share', () {
      final balances = netBalances(
        [
          _bill(
            id: 'gift',
            description: 'Tickets bought for Bob and Charlie',
            totalAmountPaise: 12000,
            paidByUserId: 'alice',
            sharesPaise: {'bob': 7000, 'charlie': 5000},
          ),
        ],
        participants: const [alice, bob, charlie],
      );

      expect(balances, {'alice': 12000, 'bob': -7000, 'charlie': -5000});
      expect(isBalanced(balances), isTrue);
      expect(simplifyDebts(balances), [
        const Settlement(
          fromUserId: 'bob',
          toUserId: 'alice',
          amountPaise: 7000,
        ),
        const Settlement(
          fromUserId: 'charlie',
          toUserId: 'alice',
          amountPaise: 5000,
        ),
      ]);
    });
  });
}
