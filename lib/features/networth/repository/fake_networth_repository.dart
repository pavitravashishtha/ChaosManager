import '../contracts/networth_contract.dart';

/// Fake, in-memory implementation of [NetWorthContract] for local development
/// and testing.
///
/// Intended as a drop-in stand-in to be swapped for a real Drift-backed
/// implementation later without changing any code that depends on
/// [NetWorthContract].
class FakeNetWorthRepository implements NetWorthContract {
  /// Creates an in-memory [FakeNetWorthRepository], optionally seeded with
  /// [initialAccounts].
  FakeNetWorthRepository({
    Iterable<NetWorthAccount> initialAccounts = const [],
  }) {
    for (final account in initialAccounts) {
      _accounts[account.id] = account;
    }
  }

  final Map<String, NetWorthAccount> _accounts = {};

  /// Read-only snapshot of all stored records (including soft-deleted ones),
  /// useful for inspection in tests and local debugging.
  List<NetWorthAccount> get allAccounts => List.unmodifiable(_accounts.values);

  @override
  Future<void> addAccount(NetWorthAccount account) {
    _accounts[account.id] = account;
    return Future.value();
  }

  @override
  Future<void> editAccount(NetWorthAccount account) {
    if (_accounts.containsKey(account.id)) {
      _accounts[account.id] = account;
    }
    return Future.value();
  }

  @override
  Future<void> softDeleteAccount(String id) {
    final existing = _accounts[id];
    if (existing != null) {
      _accounts[id] = NetWorthAccount(
        id: existing.id,
        name: existing.name,
        type: existing.type,
        balancePaise: existing.balancePaise,
        updatedAt: existing.updatedAt,
        deleted: true,
      );
    }
    return Future.value();
  }

  @override
  Future<List<NetWorthAccount>> getAllAccounts() {
    final active = _accounts.values
        .where((account) => !account.deleted)
        .toList();
    return Future.value(active);
  }

  @override
  Future<void> updateBalance(String accountId, int newBalancePaise) {
    final existing = _accounts[accountId];
    if (existing != null) {
      _accounts[accountId] = NetWorthAccount(
        id: existing.id,
        name: existing.name,
        type: existing.type,
        balancePaise: newBalancePaise,
        updatedAt: DateTime.now().toUtc(),
        deleted: existing.deleted,
      );
    }
    return Future.value();
  }
}
