import '../contracts/networth_contract.dart';

/// Sums [NetWorthAccount.balancePaise] across all non-deleted [accounts].
///
/// Loan balances are negative, so they naturally reduce the total net worth.
/// Includes `AccountType.other` balances as well.
int totalNetWorth(List<NetWorthAccount> accounts) {
  var total = 0;
  for (final account in accounts) {
    if (!account.deleted) {
      total += account.balancePaise;
    }
  }
  return total;
}

/// Sums [NetWorthAccount.balancePaise] across non-deleted asset accounts
/// (`cash`, `bank`, and `investment`).
int totalAssets(List<NetWorthAccount> accounts) {
  var total = 0;
  for (final account in accounts) {
    if (account.deleted) {
      continue;
    }
    if (account.type == AccountType.cash ||
        account.type == AccountType.bank ||
        account.type == AccountType.investment) {
      total += account.balancePaise;
    }
  }
  return total;
}

/// Sums non-deleted `AccountType.loan` accounts and returns the total as a
/// positive magnitude in paise.
int totalLiabilities(List<NetWorthAccount> accounts) {
  var total = 0;
  for (final account in accounts) {
    if (!account.deleted && account.type == AccountType.loan) {
      total += account.balancePaise.abs();
    }
  }
  return total;
}
