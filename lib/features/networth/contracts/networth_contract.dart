/// Category of an account tracked in net worth calculations.
enum AccountType { cash, bank, investment, loan, other }

/// Data model representing a financial account or liability in net worth.
class NetWorthAccount {
  /// Creates an immutable [NetWorthAccount] record.
  const NetWorthAccount({
    required this.id,
    required this.name,
    required this.type,
    required this.balancePaise,
    required this.updatedAt,
    this.deleted = false,
  });

  /// Unique identifier (UUID) for this account.
  final String id;

  /// Human-readable account label (e.g. `"HDFC Savings"` or `"Home Loan"`).
  final String name;

  /// Classification of this account ([AccountType]).
  final AccountType type;

  /// Current account balance in whole paise (negative for loans/liabilities).
  final int balancePaise;

  /// Timestamp of the last modification, in UTC.
  final DateTime updatedAt;

  /// Whether this record has been soft-deleted.
  final bool deleted;
}

/// Contract for operations on net worth accounts.
abstract class NetWorthContract {
  /// Adds a new [account] record.
  Future<void> addAccount(NetWorthAccount account);

  /// Updates an existing [account] record identified by [NetWorthAccount.id].
  Future<void> editAccount(NetWorthAccount account);

  /// Soft-deletes the account with the given [id] by setting `deleted = true`.
  ///
  /// Implementations must never perform a hard delete.
  Future<void> softDeleteAccount(String id);

  /// Returns all non-deleted accounts.
  Future<List<NetWorthAccount>> getAllAccounts();

  /// Updates the balance of the account identified by [accountId] to
  /// [newBalancePaise].
  Future<void> updateBalance(String accountId, int newBalancePaise);
}
