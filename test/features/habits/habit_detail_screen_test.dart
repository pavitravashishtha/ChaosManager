import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/contracts/fake_tasks.dart';
import 'package:planner/contracts/task_provider.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/database_provider.dart';
import 'package:planner/features/habits/habit_detail_screen.dart';

void main() {
  testWidgets('detail screen counts and colors completed, missed, rest days',
      (tester) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final fakeTasks = FakeTasks();

    // Mon–Fri habit started Mon Dec 21 2026; "now" is Thu Dec 31, 07:00
    // (inside the default 8h grace window).
    final habit = Habit(
      id: 'h1',
      updatedAt: DateTime.utc(2026, 12, 21),
      deleted: false,
      name: 'Run',
      weekdays: '12345',
      startDate: DateTime(2026, 12, 21),
    );
    final now = DateTime(2026, 12, 31, 7);

    // Completed: 21, 22, 24, 28, 29, 30. Missed: 23 (task left undone), 25.
    // Rest: Sat 26, Sun 27. Today (31): pending.
    final doneDays = [21, 22, 24, 28, 29, 30];
    for (final d in doneDays) {
      await fakeTasks.add('Run', date: DateTime(2026, 12, d), habitId: 'h1');
    }
    for (var id = 0; id < doneDays.length; id++) {
      await fakeTasks.setDone('$id', true);
    }
    await fakeTasks.add('Run', date: DateTime(2026, 12, 23), habitId: 'h1');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) {
            ref.onDispose(db.close);
            return db;
          }),
          taskContractProvider.overrideWithValue(fakeTasks),
        ],
        child: MaterialApp(home: HabitDetailScreen(habit: habit, now: now)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Run'), findsOneWidget);
    // Anchor falls back to Dec 30 (grace): 30, 29, 28 done, 27/26 rest,
    // 25 missed -> streak 3. Six completions -> level 1.
    expect(find.text('Streak: 3  •  Level 1'), findsOneWidget);
    expect(find.text('Last 11 days'), findsOneWidget);
    expect(find.text('Completed: 6  •  Missed: 2  •  Rest: 2'), findsOneWidget);

    final squares = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('history-day-'),
    );
    expect(squares, findsNWidgets(11));

    Color colorOf(int day) {
      final box = tester.widget<Container>(
        find.byKey(ValueKey(HabitDetailScreen.dayKey(DateTime(2026, 12, day)))),
      );
      return (box.decoration! as BoxDecoration).color!;
    }

    expect(colorOf(21), HabitDetailScreen.completedColor);
    expect(colorOf(30), HabitDetailScreen.completedColor);
    expect(colorOf(23), HabitDetailScreen.missedColor);
    expect(colorOf(25), HabitDetailScreen.missedColor);
    expect(colorOf(26), HabitDetailScreen.restColor);
    expect(colorOf(27), HabitDetailScreen.restColor);
    expect(colorOf(31), HabitDetailScreen.pendingColor);

    // Oldest first, most recent last.
    final keys = tester
        .widgetList(squares)
        .map((w) => (w.key! as ValueKey<String>).value)
        .toList();
    expect(keys.first, HabitDetailScreen.dayKey(DateTime(2026, 12, 21)));
    expect(keys.last, HabitDetailScreen.dayKey(DateTime(2026, 12, 31)));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  testWidgets('detail screen uses singular "Last 1 day" for a 1-day history',
      (tester) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final fakeTasks = FakeTasks();
    final today = DateTime(2026, 12, 31, 12, 0);
    final habit = Habit(
      id: 'h-one',
      updatedAt: DateTime.utc(2026, 12, 31),
      deleted: false,
      name: 'Stretch',
      weekdays: '1234567',
      startDate: DateTime(2026, 12, 31),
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
        child: MaterialApp(home: HabitDetailScreen(habit: habit, now: today)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Last 1 day'), findsOneWidget);
    expect(find.text('Last 1 days'), findsNothing);
    expect(
      HabitDetailScreen.restColor,
      isNot(equals(HabitDetailScreen.pendingColor)),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
