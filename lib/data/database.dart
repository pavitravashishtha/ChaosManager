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
  TextColumn get goalPeriod => text().withDefault(const Constant('day'))();
  BoolColumn get done => boolean().withDefault(const Constant(false))();

  @override
  List<Set<Column>> get uniqueKeys => [
        {habitId, scheduledDate},
      ];
}

class TaskTags extends Table {
  TextColumn get taskId => text()();
  TextColumn get tagId => text()();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  // The pair of UUIDs identifies the row, so devices cannot create duplicates.
  @override
  Set<Column> get primaryKey => {taskId, tagId};
}

class Habits extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get teamId => text().nullable()();
  // Days it repeats, 1 = Monday. "1234567" means every day.
  TextColumn get weekdays => text().withDefault(const Constant('1234567'))();
  IntColumn get targetMinutes => integer().nullable()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
}

class Expenses extends Table with SyncColumns {
  IntColumn get amountPaise => integer()();
  TextColumn get tagId => text().nullable()();
  TextColumn get teamId => text().nullable()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
}

class Budgets extends Table with SyncColumns {
  // Written as "2027-01".
  TextColumn get month => text()();
  // Empty means the overall budget.
  TextColumn get tagId => text().nullable()();
  IntColumn get limitPaise => integer()();
}

@DriftDatabase(tables: [Tags, Tasks, TaskTags, Habits, Expenses, Budgets])
class AppDatabase extends _$AppDatabase {
  // Tests pass in an in-memory database. The app passes nothing.
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'planner'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.alterTable(TableMigration(
              taskTags,
              newColumns: [taskTags.updatedAt, taskTags.deleted],
              columnTransformer: {taskTags.updatedAt: currentDateAndTime},
            ));
          }
        },
      );
}
