import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/contracts/expense_contract.dart';
import 'package:planner/contracts/expense_provider.dart';
import 'package:planner/contracts/task_provider.dart';
import 'package:planner/data/database.dart';

AppDatabase _openMemoryDb({void Function(dynamic rawDb)? setup}) {
  return AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(setup: setup),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  group('TaskTags sync behavior', () {
    test(
      'soft-deletes, skips deleted reads, and revives same row id',
      () async {
        final db = _openMemoryDb();
        addTearDown(db.close);

        await db.addTaskTag('task-1', 'tag-a');
        await db.addTaskTag('task-1', 'tag-b');

        final initial = await db.getTaskTagsForTask('task-1');
        expect(initial.map((r) => r.tagId).toSet(), {'tag-a', 'tag-b'});
        final tagARow = initial.firstWhere((r) => r.tagId == 'tag-a');
        expect(tagARow.id, isNotEmpty);
        expect(tagARow.deleted, isFalse);

        // Soft-delete tag-a and verify active reads skip it.
        await db.removeTaskTag('task-1', 'tag-a');
        final afterRemove = await db.getTaskTagsForTask('task-1');
        expect(afterRemove.map((r) => r.tagId).toList(), ['tag-b']);

        // Raw table still holds the soft-deleted row with deleted = true.
        final allRows = await db.select(db.taskTags).get();
        final deletedRow = allRows.firstWhere((r) => r.id == tagARow.id);
        expect(deletedRow.deleted, isTrue);

        // Re-adding revives the exact same row (same UUID id).
        await db.addTaskTag('task-1', 'tag-a');
        final afterRevive = await db.getTaskTagsForTask('task-1');
        expect(afterRevive.map((r) => r.tagId).toSet(), {'tag-a', 'tag-b'});
        final revivedRow = afterRevive.firstWhere((r) => r.tagId == 'tag-a');
        expect(revivedRow.id, tagARow.id);
        expect(revivedRow.deleted, isFalse);
        expect(!revivedRow.updatedAt.isBefore(tagARow.updatedAt), isTrue);
      },
    );

    test('enforces unique (taskId, tagId) constraint', () async {
      final db = _openMemoryDb();
      addTearDown(db.close);

      await db
          .into(db.taskTags)
          .insert(TaskTagsCompanion.insert(taskId: 'task-1', tagId: 'tag-a'));

      expect(
        () => db
            .into(db.taskTags)
            .insert(TaskTagsCompanion.insert(taskId: 'task-1', tagId: 'tag-a')),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('Schema migrations to the latest version', () {
    test(
      'migrates from schema v1 keeping TaskTags and Expenses data',
      () async {
        final db = _openMemoryDb(
          setup: (rawDb) {
            rawDb.execute('''
            CREATE TABLE tags (
              id TEXT NOT NULL PRIMARY KEY,
              updated_at INTEGER NOT NULL,
              deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
              name TEXT NOT NULL,
              parent_id TEXT NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE tasks (
              id TEXT NOT NULL PRIMARY KEY,
              updated_at INTEGER NOT NULL,
              deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
              title TEXT NOT NULL,
              description TEXT NULL,
              parent_id TEXT NULL,
              habit_id TEXT NULL,
              team_id TEXT NULL,
              priority INTEGER NOT NULL DEFAULT 1,
              start_date INTEGER NULL,
              scheduled_date INTEGER NULL,
              deadline INTEGER NULL,
              estimate_minutes INTEGER NULL,
              actual_minutes INTEGER NULL,
              goal_period TEXT NOT NULL DEFAULT 'day',
              done INTEGER NOT NULL DEFAULT 0 CHECK (done IN (0, 1)),
              UNIQUE (habit_id, scheduled_date)
            );
          ''');
            rawDb.execute('''
            CREATE TABLE task_tags (
              task_id TEXT NOT NULL,
              tag_id TEXT NOT NULL,
              PRIMARY KEY (task_id, tag_id)
            );
          ''');
            rawDb.execute('''
            CREATE TABLE habits (
              id TEXT NOT NULL PRIMARY KEY,
              updated_at INTEGER NOT NULL,
              deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
              name TEXT NOT NULL,
              team_id TEXT NULL,
              weekdays TEXT NOT NULL DEFAULT '1234567',
              target_minutes INTEGER NULL,
              start_date INTEGER NOT NULL,
              end_date INTEGER NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE expenses (
              id TEXT NOT NULL PRIMARY KEY,
              updated_at INTEGER NOT NULL,
              deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
              amount_paise INTEGER NOT NULL,
              tag_id TEXT NULL,
              team_id TEXT NULL,
              date INTEGER NOT NULL,
              note TEXT NULL,
              payment_method TEXT NULL
            );
          ''');
            rawDb.execute('''
            CREATE TABLE budgets (
              id TEXT NOT NULL PRIMARY KEY,
              updated_at INTEGER NOT NULL,
              deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
              month TEXT NOT NULL,
              tag_id TEXT NULL,
              limit_paise INTEGER NOT NULL
            );
          ''');

            rawDb.execute(
              "INSERT INTO task_tags (task_id, tag_id) VALUES ('t1', 'g1'), ('t1', 'g2'), ('t2', 'g1');",
            );
            rawDb.execute(
              "INSERT INTO expenses (id, updated_at, deleted, amount_paise, tag_id, team_id, date, note, payment_method) "
              "VALUES ('e1', 1767000000, 0, 25000, 'g1', NULL, 1767000000, 'Chai', 'UPI');",
            );
            rawDb.execute('PRAGMA user_version = 1;');
          },
        );
        addTearDown(db.close);

        final migratedTaskTags = await db.select(db.taskTags).get();
        expect(migratedTaskTags.length, 3);
        // Every migrated row got its own unique UUID id and deleted = false.
        expect(migratedTaskTags.map((r) => r.id).toSet().length, 3);
        expect(migratedTaskTags.every((r) => r.id.isNotEmpty), isTrue);
        expect(migratedTaskTags.every((r) => r.deleted == false), isTrue);
        expect(migratedTaskTags.map((r) => '${r.taskId}:${r.tagId}').toSet(), {
          't1:g1',
          't1:g2',
          't2:g1',
        });

        final migratedExpenses = await db.select(db.expenses).get();
        expect(migratedExpenses.length, 1);
        final ExpenseRow expense = migratedExpenses.single;
        expect(expense.id, 'e1');
        expect(expense.amountPaise, 25000);
        expect(expense.paymentMethod, 'UPI');
        expect(expense.isFixedCost, isFalse);
      },
    );

    test('migrates from schema v2 preserving TaskTags updatedAt and deleted', () async {
      final db = _openMemoryDb(
        setup: (rawDb) {
          rawDb.execute('''
              CREATE TABLE tasks (
                id TEXT NOT NULL PRIMARY KEY,
                updated_at INTEGER NOT NULL,
                deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
                title TEXT NOT NULL,
                description TEXT NULL,
                parent_id TEXT NULL,
                habit_id TEXT NULL,
                team_id TEXT NULL,
                priority INTEGER NOT NULL DEFAULT 1,
                start_date INTEGER NULL,
                scheduled_date INTEGER NULL,
                deadline INTEGER NULL,
                estimate_minutes INTEGER NULL,
                actual_minutes INTEGER NULL,
                goal_period TEXT NOT NULL DEFAULT 'day',
                done INTEGER NOT NULL DEFAULT 0 CHECK (done IN (0, 1)),
                UNIQUE (habit_id, scheduled_date)
              );
            ''');
          rawDb.execute('''
              CREATE TABLE habits (
                id TEXT NOT NULL PRIMARY KEY,
                updated_at INTEGER NOT NULL,
                deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
                name TEXT NOT NULL,
                team_id TEXT NULL,
                weekdays TEXT NOT NULL DEFAULT '1234567',
                target_minutes INTEGER NULL,
                start_date INTEGER NOT NULL,
                end_date INTEGER NULL
              );
            ''');
          rawDb.execute('''
              CREATE TABLE task_tags (
                task_id TEXT NOT NULL,
                tag_id TEXT NOT NULL,
                updated_at INTEGER NOT NULL,
                deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
                PRIMARY KEY (task_id, tag_id)
              );
            ''');
          rawDb.execute('''
              CREATE TABLE expenses (
                id TEXT NOT NULL PRIMARY KEY,
                updated_at INTEGER NOT NULL,
                deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
                amount_paise INTEGER NOT NULL,
                tag_id TEXT NULL,
                team_id TEXT NULL,
                date INTEGER NOT NULL,
                note TEXT NULL,
                payment_method TEXT NULL
              );
            ''');
          rawDb.execute(
            "INSERT INTO task_tags (task_id, tag_id, updated_at, deleted) "
            "VALUES ('t1', 'g1', 1767000000, 0), ('t1', 'g2', 1767001234, 1);",
          );
          rawDb.execute(
            "INSERT INTO expenses (id, updated_at, deleted, amount_paise, date) "
            "VALUES ('e2', 1767000000, 0, 150000, 1767000000);",
          );
          rawDb.execute('PRAGMA user_version = 2;');
        },
      );
      addTearDown(db.close);

      final allTaskTags = await db.select(db.taskTags).get();
      expect(allTaskTags.length, 2);
      expect(allTaskTags.map((r) => r.id).toSet().length, 2);

      final active = allTaskTags.firstWhere((r) => r.tagId == 'g1');
      final deleted = allTaskTags.firstWhere((r) => r.tagId == 'g2');
      expect(active.deleted, isFalse);
      expect(deleted.deleted, isTrue);
      expect(deleted.updatedAt.millisecondsSinceEpoch ~/ 1000, 1767001234);

      // Active reader skips the soft-deleted row preserved from v2.
      final activeOnly = await db.getTaskTagsForTask('t1');
      expect(activeOnly.map((r) => r.tagId).toList(), ['g1']);

      final expenses = await db.select(db.expenses).get();
      expect(expenses.single.isFixedCost, isFalse);

      // The new columns and table can be read after upgrading.
      expect(await db.select(db.tasks).get(), isEmpty);
      expect(await db.select(db.habits).get(), isEmpty);
      expect(await db.select(db.fixedSlots).get(), isEmpty);
    });
  });

  group('Contracts and providers', () {
    test('Expense and Budget coexist with ExpenseRow and BudgetRow', () {
      final now = DateTime.utc(2026, 12, 31);
      final expenseWithoutPayment = Expense(
        id: 'e1',
        amountPaise: 5000,
        date: now,
        updatedAt: now,
      );
      final expenseWithPayment = Expense(
        id: 'e2',
        amountPaise: 100000,
        date: now,
        paymentMethod: 'UPI',
        isFixedCost: true,
        updatedAt: now,
      );
      final budget = Budget(
        id: 'b1',
        month: '2026-12',
        limitPaise: 500000,
        updatedAt: now,
      );

      expect(expenseWithoutPayment.paymentMethod, isNull);
      expect(expenseWithoutPayment.isFixedCost, isFalse);
      expect(expenseWithPayment.paymentMethod, 'UPI');
      expect(expenseWithPayment.isFixedCost, isTrue);
      expect(budget.limitPaise, 500000);
      expect(ExpenseRow, isNot(equals(Expense)));
      expect(BudgetRow, isNot(equals(Budget)));
    });

    test('contract providers throw UnimplementedError by default', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final throwsUnimplemented = throwsA(
        isA<ProviderException>().having(
          (e) => e.exception,
          'exception',
          isA<UnimplementedError>(),
        ),
      );

      expect(() => container.read(taskContractProvider), throwsUnimplemented);
      expect(
        () => container.read(expenseContractProvider),
        throwsUnimplemented,
      );
      expect(() => container.read(budgetContractProvider), throwsUnimplemented);
    });
  });
}
