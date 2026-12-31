import 'package:chaos_manager/features/networth/contracts/networth_contract.dart';
import 'package:chaos_manager/features/networth/logic/networth_calculator.dart';
import 'package:chaos_manager/features/networth/repository/fake_networth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

NetWorthAccount _account({
  required String id,
  String name = 'Account',
  required AccountType type,
  required int balancePaise,
  bool deleted = false,
}) {
  return NetWorthAccount(
    id: id,
    name: name,
    type: type,
    balancePaise: balancePaise,
    updatedAt: DateTime.utc(2026, 12, 31),
    deleted: deleted,
  );
}

void main() {
  group('networth_calculator', () {
    test('computes total net worth with a mix of asset and loan accounts', () {
      final accounts = [
        _account(
          id: 'a1',
          name: 'Wallet',
          type: AccountType.cash,
          balancePaise: 50000,
        ),
        _account(
          id: 'a2',
          name: 'SBI Savings',
          type: AccountType.bank,
          balancePaise: 1500000,
        ),
        _account(
          id: 'a3',
          name: 'Index Fund',
          type: AccountType.investment,
          balancePaise: 3000000,
        ),
        _account(
          id: 'a4',
          name: 'Education Loan',
          type: AccountType.loan,
          balancePaise: -1200000,
        ),
        _account(
          id: 'a5',
          name: 'Security Deposit',
          type: AccountType.other,
          balancePaise: 200000,
        ),
      ];

      // 50,000 + 1,500,000 + 3,000,000 - 1,200,000 + 200,000 = 3,550,000
      expect(totalNetWorth(accounts), 3550000);
    });

    test('splits assets and liabilities correctly', () {
      final accounts = [
        _account(id: 'c1', type: AccountType.cash, balancePaise: 25000),
        _account(id: 'b1', type: AccountType.bank, balancePaise: 400000),
        _account(id: 'i1', type: AccountType.investment, balancePaise: 850000),
        _account(id: 'l1', type: AccountType.loan, balancePaise: -300000),
        _account(id: 'l2', type: AccountType.loan, balancePaise: -125000),
        _account(id: 'o1', type: AccountType.other, balancePaise: 100000),
      ];

      // Assets = cash + bank + investment only (excludes other & loans)
      expect(totalAssets(accounts), 1275000);
      // Liabilities = sum of loan magnitudes (positive)
      expect(totalLiabilities(accounts), 425000);
    });

    test('excludes soft-deleted accounts from all calculations', () {
      final accounts = [
        _account(id: 'b1', type: AccountType.bank, balancePaise: 500000),
        _account(
          id: 'b-del',
          type: AccountType.bank,
          balancePaise: 999900,
          deleted: true,
        ),
        _account(id: 'l1', type: AccountType.loan, balancePaise: -100000),
        _account(
          id: 'l-del',
          type: AccountType.loan,
          balancePaise: -888800,
          deleted: true,
        ),
      ];

      expect(totalNetWorth(accounts), 400000);
      expect(totalAssets(accounts), 500000);
      expect(totalLiabilities(accounts), 100000);
    });

    test('returns 0 across all totals when accounts list is empty', () {
      expect(totalNetWorth(const []), 0);
      expect(totalAssets(const []), 0);
      expect(totalLiabilities(const []), 0);
    });
  });

  group('FakeNetWorthRepository', () {
    test('adds, edits, updates balance, and soft-deletes accounts', () async {
      final repo = FakeNetWorthRepository();
      final bank = _account(
        id: 'acc-1',
        name: 'HDFC',
        type: AccountType.bank,
        balancePaise: 250000,
      );
      final loan = _account(
        id: 'acc-2',
        name: 'Car Loan',
        type: AccountType.loan,
        balancePaise: -500000,
      );

      await repo.addAccount(bank);
      await repo.addAccount(loan);

      expect((await repo.getAllAccounts()).map((a) => a.id), [
        'acc-1',
        'acc-2',
      ]);

      await repo.updateBalance('acc-1', 300000);
      var accounts = await repo.getAllAccounts();
      expect(
        accounts.firstWhere((a) => a.id == 'acc-1').balancePaise,
        300000,
      );

      await repo.editAccount(
        _account(
          id: 'acc-1',
          name: 'HDFC Salary',
          type: AccountType.bank,
          balancePaise: 320000,
        ),
      );
      accounts = await repo.getAllAccounts();
      expect(
        accounts.firstWhere((a) => a.id == 'acc-1').name,
        'HDFC Salary',
      );

      await repo.softDeleteAccount('acc-2');
      final active = await repo.getAllAccounts();
      expect(active.map((a) => a.id), ['acc-1']);
      expect(repo.allAccounts, hasLength(2));
      expect(
        repo.allAccounts.firstWhere((a) => a.id == 'acc-2').deleted,
        isTrue,
      );
    });
  });
}
