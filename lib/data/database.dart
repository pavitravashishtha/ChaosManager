import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

part 'database.g.dart';

/// Columns every main table needs, so sync works later.
mixin SyncColumns on Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Tags extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get parentId => text().nullable()();
}

class Tasks extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get parentId => text().nullable()();
  TextColumn get habitId => text().nullable()();
  TextColumn get teamId => text().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(1))();
  DateTimeColumn get startDate => dateTime().nullable()();
  // Always midnight of the day, so one habit cannot appear twice.
  DateTimeColumn get scheduledDate => dateTime().nullable()();
  DateTimeColumn get deadline => dateTime().nullable()();
  IntColumn get estimateMinutes => integer().nullable()();
  IntColumn get actualMinutes => integer().nullable()();
  IntColumn get startMinute => integer().nullable()();
  TextColumn get goalPeriod => text().withDefault(const Constant('day'))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {habitId, scheduledDate},
  ];
}

class TaskTags extends Table with SyncColumns {
  TextColumn get taskId => text()();
  TextColumn get tagId => text()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {taskId, tagId},
  ];
}

class Habits extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get teamId => text().nullable()();
  // Days it repeats, 1 = Monday. "1234567" means every day.
  TextColumn get weekdays => text().withDefault(const Constant('1234567'))();
  IntColumn get targetMinutes => integer().nullable()();
  IntColumn get startMinute => integer().nullable()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
}

@DataClassName('ExpenseRow')
class Expenses extends Table with SyncColumns {
  IntColumn get amountPaise => integer()();
  TextColumn get tagId => text().nullable()();
  TextColumn get teamId => text().nullable()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
  BoolColumn get isFixedCost => boolean().withDefault(const Constant(false))();
}

@DataClassName('BudgetRow')
class Budgets extends Table with SyncColumns {
  // Written as "2027-01".
  TextColumn get month => text()();
  // Empty means the overall budget.
  TextColumn get tagId => text().nullable()();
  IntColumn get limitPaise => integer()();
}

@DataClassName('FixedSlotRow')
class FixedSlots extends Table with SyncColumns {
  TextColumn get title => text()();
  IntColumn get weekday => integer()(); // 1 = Monday, 7 = Sunday
  IntColumn get startMinute => integer()(); // minutes after midnight (0..1439)
  IntColumn get endMinute => integer()();
}

@DriftDatabase(
  tables: [Tags, Tasks, TaskTags, Habits, Expenses, Budgets, FixedSlots],
)
class AppDatabase extends _$AppDatabase {
  // Tests pass in an in-memory database. The app passes nothing.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'planner'));

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 3) {
        // Rebuild task_tags so existing v1 or v2 rows gain a unique UUID
        // primary key while keeping (task_id, tag_id) unique and preserving
        // existing updated_at / deleted values where present.
        final existingTaskTags = await customSelect('SELECT * FROM task_tags')
            .get();
        await m.deleteTable(taskTags.actualTableName);
        await m.createTable(taskTags);

        const uuid = Uuid();
        for (final row in existingTaskTags) {
          final rawId = row.data['id'] as String?;
          final id = (rawId != null && rawId.isNotEmpty) ? rawId : uuid.v4();
          final rawUpdatedAt = row.data['updated_at'];
          final updatedAt = rawUpdatedAt != null
              ? row.read<DateTime>('updated_at')
              : DateTime.now().toUtc();
          final rawDeleted = row.data['deleted'];
          final deleted = rawDeleted == 1 || rawDeleted == true;

          await into(taskTags).insert(
            TaskTagsCompanion.insert(
              id: Value(id),
              updatedAt: Value(updatedAt),
              deleted: Value(deleted),
              taskId: row.read<String>('task_id'),
              tagId: row.read<String>('tag_id'),
            ),
          );
        }

        // Add is_fixed_cost to expenses if not already present.
        final expenseColumns = await customSelect(
          "PRAGMA table_info('expenses')",
        ).get();
        final hasIsFixedCost = expenseColumns.any(
          (row) => row.read<String>('name') == 'is_fixed_cost',
        );
        if (!hasIsFixedCost) {
          await m.addColumn(expenses, expenses.isFixedCost);
        }
      }

      if (from < 4) {
        await m.addColumn(tasks, tasks.startMinute);
        await m.createTable(fixedSlots);
      }

      if (from < 5) {
        await m.addColumn(habits, habits.startMinute);
      }
    },
  );

  /// Associates [tagId] with [taskId].
  ///
  /// If a soft-deleted row already exists for `(taskId, tagId)`, revives that
  /// exact same row (keeping its UUID `id`) and updates `updatedAt`.
  Future<void> addTaskTag(String taskId, String tagId) async {
    final now = DateTime.now().toUtc();
    final existing =
        await (select(taskTags)
              ..where((t) => t.taskId.equals(taskId) & t.tagId.equals(tagId)))
            .getSingleOrNull();

    if (existing != null) {
      await (update(taskTags)..where((t) => t.id.equals(existing.id))).write(
        TaskTagsCompanion(deleted: const Value(false), updatedAt: Value(now)),
      );
      return;
    }

    await into(taskTags).insert(
      TaskTagsCompanion.insert(
        taskId: taskId,
        tagId: tagId,
        updatedAt: Value(now),
      ),
    );
  }

  /// Soft-deletes the `(taskId, tagId)` link by setting `deleted = true` and
  /// updating `updatedAt`.
  Future<void> removeTaskTag(String taskId, String tagId) async {
    await (update(taskTags)..where(
          (t) =>
              t.taskId.equals(taskId) &
              t.tagId.equals(tagId) &
              t.deleted.equals(false),
        ))
        .write(
          TaskTagsCompanion(
            deleted: const Value(true),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  /// Returns all non-deleted `TaskTag` rows for [taskId].
  Future<List<TaskTag>> getTaskTagsForTask(String taskId) {
    return (select(
      taskTags,
    )..where((t) => t.taskId.equals(taskId) & t.deleted.equals(false))).get();
  }

  /// Watches all non-deleted `TaskTag` rows for [taskId].
  Stream<List<TaskTag>> watchTaskTagsForTask(String taskId) {
    return (select(
      taskTags,
    )..where((t) => t.taskId.equals(taskId) & t.deleted.equals(false))).watch();
  }
}
