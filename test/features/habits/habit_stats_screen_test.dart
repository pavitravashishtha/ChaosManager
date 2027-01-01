import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/contracts/fake_tasks.dart';
import 'package:planner/contracts/task_provider.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/database_provider.dart';
import 'package:planner/features/habits/habit_stats_screen.dart';
import 'package:planner/features/habits/habits_screen.dart';

AppDatabase _createMemoryDb() {
  return AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

void main() {
  testWidgets('HabitStatsScreen renders accurate stats per active habit',
      (tester) async {
    final db = _createMemoryDb();
    final fakeTasks = FakeTasks();
    final now = DateTime(2026, 12, 31, 12, 0);

    // Habit 1 (daily): 10-day streak in Oct, then 3-day current streak in Dec.
    // 30-day window (Dec 2..Dec 31) has 3/30 = 10%, total = 13.
    await db.into(db.habits).insert(
          HabitsCompanion.insert(
            id: const Value('h-run'),
            name: 'Run',
            weekdays: const Value('1234567'),
            startDate: DateTime(2026, 10, 1),
          ),
        );
    var taskId = 0;
    for (var d = 1; d <= 10; d++) {
      await fakeTasks.add('Run', date: DateTime(2026, 10, d), habitId: 'h-run');
      await fakeTasks.setDone('${taskId++}', true);
    }
    for (var d = 29; d <= 31; d++) {
      await fakeTasks.add('Run', date: DateTime(2026, 12, d), habitId: 'h-run');
      await fakeTasks.setDone('${taskId++}', true);
    }

    // Habit 2 (Mon–Fri): started Dec 22 (10-day window -> 8 weekdays, 2 weekend
    // rest days). 6 done (22, 23, 24, 29, 30, 31) -> current 3, best 3,
    // rate 6/8 = 75%, total 6.
    await db.into(db.habits).insert(
          HabitsCompanion.insert(
            id: const Value('h-read'),
            name: 'Read',
            weekdays: const Value('12345'),
            startDate: DateTime(2026, 12, 22),
          ),
        );
    for (final d in [22, 23, 24, 29, 30, 31]) {
      await fakeTasks.add('Read',
          date: DateTime(2026, 12, d), habitId: 'h-read');
      await fakeTasks.setDone('${taskId++}', true);
    }

    // Habit 3 (Sunday-only): started Thu Dec 31, checked Thu Dec 31 -> zero
    // scheduled days in window, so 30d rate must show "—" rather than "0%".
    await db.into(db.habits).insert(
          HabitsCompanion.insert(
            id: const Value('h-sunday'),
            name: 'Sunday review',
            weekdays: const Value('7'),
            startDate: DateTime(2026, 12, 31),
          ),
        );

    // Archived habit (endDate in past): excluded from active stats list.
    await db.into(db.habits).insert(
          HabitsCompanion.insert(
            id: const Value('h-archived'),
            name: 'Old habit',
            startDate: DateTime(2026, 10, 1),
            endDate: Value(DateTime(2026, 11, 1)),
          ),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
          taskContractProvider.overrideWithValue(fakeTasks),
        ],
        child: MaterialApp(home: HabitStatsScreen(now: now)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Run'), findsOneWidget);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Sunday review'), findsOneWidget);
    expect(find.text('Old habit'), findsNothing);

    // Run stats: current 3, best 10, 30d rate 10%, total 13.
    expect(find.text('Best: 10'), findsOneWidget);
    expect(find.text('30d rate: 10%'), findsOneWidget);
    expect(find.text('Total: 13'), findsOneWidget);

    // Read stats: current 3, best 3, 30d rate 75%, total 6.
    expect(find.text('Current: 3'), findsNWidgets(2));
    expect(find.text('Best: 3'), findsOneWidget);
    expect(find.text('30d rate: 75%'), findsOneWidget);
    expect(find.text('Total: 6'), findsOneWidget);

    // Sunday review: all-rest window shows em-dash instead of misleading 0%.
    expect(find.text('30d rate: —'), findsOneWidget);
    expect(find.text('30d rate: 0%'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  testWidgets('AppBar bar-chart button on HabitsScreen opens HabitStatsScreen',
      (tester) async {
    final db = _createMemoryDb();
    final fakeTasks = FakeTasks();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
          taskContractProvider.overrideWithValue(fakeTasks),
        ],
        child: const MaterialApp(home: HabitsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Habit stats'));
    await tester.pumpAndSettle();

    expect(find.byType(HabitStatsScreen), findsOneWidget);
    expect(find.text('Habit stats'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
