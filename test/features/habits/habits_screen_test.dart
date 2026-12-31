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
import 'package:planner/features/habits/habits_screen.dart';

AppDatabase _createMemoryDb() {
  return AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

Widget _buildTestApp({
  required AppDatabase db,
  required FakeTasks fakeTasks,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWith((ref) {
        ref.onDispose(db.close);
        return db;
      }),
      taskContractProvider.overrideWithValue(fakeTasks),
    ],
    child: const MaterialApp(home: HabitsScreen()),
  );
}

void main() {
  group('HabitsScreen', () {
    testWidgets('shows streak 0 and level 1 for a habit with no completions',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              name: 'Drink water',
              startDate: today,
            ),
          );

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      expect(find.text('Drink water'), findsOneWidget);
      expect(find.text('Streak: 0  •  Level 1'), findsOneWidget);

      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });

    testWidgets('marking today done increases the streak immediately',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              name: 'Read 20 pages',
              startDate: today,
            ),
          );

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      expect(find.text('Streak: 0  •  Level 1'), findsOneWidget);

      // Tap today's checkbox to mark the habit complete.
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      expect(find.text('Streak: 1  •  Level 1'), findsOneWidget);
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });

    testWidgets('adding a new habit via the dialog shows it in the list',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      expect(find.text('No habits yet. Tap + to add one.'), findsOneWidget);

      // Open the add-habit dialog.
      await tester.tap(find.byTooltip('Add habit'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Morning walk');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('Morning walk'), findsOneWidget);
      expect(find.text('Streak: 0  •  Level 1'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });

    testWidgets('tapping a habit tile opens its detail screen',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              id: const Value('h-stretch'),
              name: 'Stretch',
              startDate: DateTime(now.year, now.month, now.day),
            ),
          );

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();
      expect(find.byType(HabitDetailScreen), findsNothing);

      // Tap the tile title, not the checkbox.
      await tester.tap(find.text('Stretch'));
      await tester.pumpAndSettle();

      expect(find.byType(HabitDetailScreen), findsOneWidget);
      expect(find.text('Habit history'), findsOneWidget);
      // Today's checkbox was not toggled by the tile tap.
      await tester.pageBack();
      await tester.pumpAndSettle();
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });

    testWidgets('editing a habit updates it in place rather than duplicating',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              id: const Value('h-edit'),
              name: 'Old name',
              weekdays: const Value('12345'),
              startDate: DateTime(now.year, now.month, now.day),
            ),
          );

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      expect(find.text('Old name'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit habit'));
      await tester.pumpAndSettle();

      expect(find.text('Edit habit'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'New name');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('New name'), findsOneWidget);
      expect(find.text('Old name'), findsNothing);
      // Only a single habit card exists (updated in place, not duplicated).
      expect(find.byType(Card), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });

    testWidgets(
        'archiving removes habit from default list and preserves it in archived view',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              id: const Value('h-archive'),
              name: 'Evening journal',
              startDate: today,
            ),
          );

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      // Mark today done so the habit has recorded history before archiving.
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(find.text('Streak: 1  •  Level 1'), findsOneWidget);

      // Tap Archive and confirm in the dialog.
      await tester.tap(find.byTooltip('Archive habit'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          "Archive this habit? It'll stop showing up, but its history is kept.",
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      // Removed from default active list.
      expect(find.text('Evening journal'), findsNothing);
      expect(find.text('No habits yet. Tap + to add one.'), findsOneWidget);

      // Switch to Archived view: appears read-only (no Checkbox) with stats intact.
      await tester.tap(find.text('Archived'));
      await tester.pumpAndSettle();
      expect(find.text('Evening journal'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
      expect(
        find.text('Streak: 1  •  Level 1  •  Total: 1'),
        findsOneWidget,
      );

      // History detail screen still opens with completion intact.
      await tester.tap(find.text('Evening journal'));
      await tester.pumpAndSettle();
      expect(find.byType(HabitDetailScreen), findsOneWidget);
      expect(find.text('Completed: 1  •  Missed: 0  •  Rest: 0'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });
  });
}
