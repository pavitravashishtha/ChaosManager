/// A participant in one or more shared [SplitBill] expenses.
class SplitParticipant {
  /// Creates a [SplitParticipant].
  const SplitParticipant({required this.id, required this.name});

  /// Unique user identifier (UUID).
  final String id;

  /// Display name for this participant.
  final String name;
}

/// A shared expense split among participants.
class SplitBill {
  /// Creates a [SplitBill].
  const SplitBill({
    required this.id,
    required this.description,
    required this.totalAmountPaise,
    required this.paidByUserId,
    required this.sharesPaise,
    required this.date,
    required this.updatedAt,
    this.deleted = false,
  });

  /// Unique identifier (UUID) for this split bill.
  final String id;

  /// Short description of the shared expense (e.g. `"Dinner"`).
  final String description;

  /// Total amount paid upfront, stored as whole paise.
  final int totalAmountPaise;

  /// Participant ID of the person who paid the bill upfront.
  final String paidByUserId;

  /// Mapping of `userId -> share owed in paise` (must sum to
  /// [totalAmountPaise]).
  final Map<String, int> sharesPaise;

  /// Calendar date of the expense.
  final DateTime date;

  /// Timestamp of the last modification, in UTC.
  final DateTime updatedAt;

  /// Whether this bill has been soft-deleted.
  final bool deleted;
}

/// A single direct payment needed to settle simplified group debts.
class Settlement {
  /// Creates a [Settlement].
  const Settlement({
    required this.fromUserId,
    required this.toUserId,
    required this.amountPaise,
  });

  /// Participant ID who sends the payment.
  final String fromUserId;

  /// Participant ID who receives the payment.
  final String toUserId;

  /// Payment amount in whole paise.
  final int amountPaise;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Settlement &&
          runtimeType == other.runtimeType &&
          fromUserId == other.fromUserId &&
          toUserId == other.toUserId &&
          amountPaise == other.amountPaise;

  @override
  int get hashCode => Object.hash(fromUserId, toUserId, amountPaise);

  @override
  String toString() =>
      'Settlement(from: $fromUserId, to: $toUserId, amountPaise: $amountPaise)';
}

/// Computes each participant's net balance across all non-deleted [bills].
///
/// Positive balance means others owe this participant money; negative balance
/// means this participant owes money to the group.
///
/// Unlike tracking "every individual debt" per bill (where A owes B for dinner
/// and B owes A for coffee separately), net balances collapse all bills into
/// one running position per person so [simplifyDebts] can produce the minimum
/// set of payments.
Map<String, int> netBalances(
  List<SplitBill> bills, {
  required List<SplitParticipant> participants,
}) {
  final balances = <String, int>{
    for (final participant in participants) participant.id: 0,
  };

  for (final bill in bills) {
    if (bill.deleted) {
      continue;
    }

    balances[bill.paidByUserId] =
        (balances[bill.paidByUserId] ?? 0) + bill.totalAmountPaise;

    for (final entry in bill.sharesPaise.entries) {
      balances[entry.key] = (balances[entry.key] ?? 0) - entry.value;
    }
  }

  return balances;
}

/// Returns `true` when all values in [netBalances] sum to `0`.
///
/// Every valid group ledger is zero-sum (every rupee owed by someone is owed
/// to someone else). Use this as a sanity check to catch inconsistent bill
/// splits before computing or displaying settlements.
bool isBalanced(Map<String, int> netBalances) {
  var total = 0;
  for (final balance in netBalances.values) {
    total += balance;
  }
  return total == 0;
}

/// Simplifies [netBalances] into the minimal list of direct [Settlement]
/// payments using greedy largest-creditor / largest-debtor matching.
///
/// **Every individual debt vs. simplified settlements:** Showing raw per-bill
/// debts forces users through redundant hops (e.g. "A owes B, B owes C" or 5
/// back-and-forth IOUs across a weekend trip). Simplified settlements net out
/// offsets and cycles first so the group settles everything with the fewest
/// possible transfers (e.g. A pays C directly in 2 payments instead of 5).
///
/// Throws an [ArgumentError] if [netBalances] does not sum to zero.
List<Settlement> simplifyDebts(Map<String, int> netBalances) {
  if (!isBalanced(netBalances)) {
    throw ArgumentError('netBalances must sum to zero to simplify debts.');
  }

  final creditors = <({String userId, int amount})>[];
  final debtors = <({String userId, int amount})>[];

  for (final entry in netBalances.entries) {
    if (entry.value > 0) {
      creditors.add((userId: entry.key, amount: entry.value));
    } else if (entry.value < 0) {
      debtors.add((userId: entry.key, amount: -entry.value));
    }
  }

  int byLargestThenId(
    ({String userId, int amount}) a,
    ({String userId, int amount}) b,
  ) {
    final amountCmp = b.amount.compareTo(a.amount);
    if (amountCmp != 0) {
      return amountCmp;
    }
    return a.userId.compareTo(b.userId);
  }

  final settlements = <Settlement>[];
  while (creditors.isNotEmpty && debtors.isNotEmpty) {
    creditors.sort(byLargestThenId);
    debtors.sort(byLargestThenId);

    final creditor = creditors.first;
    final debtor = debtors.first;
    final transfer =
        creditor.amount < debtor.amount ? creditor.amount : debtor.amount;

    settlements.add(
      Settlement(
        fromUserId: debtor.userId,
        toUserId: creditor.userId,
        amountPaise: transfer,
      ),
    );

    if (creditor.amount == transfer) {
      creditors.removeAt(0);
    } else {
      creditors[0] = (
        userId: creditor.userId,
        amount: creditor.amount - transfer,
      );
    }

    if (debtor.amount == transfer) {
      debtors.removeAt(0);
    } else {
      debtors[0] = (
        userId: debtor.userId,
        amount: debtor.amount - transfer,
      );
    }
  }

  return settlements;
}
