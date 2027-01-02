import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/contracts/fake_tasks.dart';
import 'package:planner/contracts/task_provider.dart';
import 'package:planner/data/database.dart';
import 'package:planner/data/database_provider.dart';
import 'package:planner/features/habits/habit_detail_screen.dart';
import 'package:planner/features/habits/habits_repository.dart';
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

    testWidgets('tapping Undo in SnackBar reverts tick and streak/level',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              name: 'Meditate',
              startDate: today,
            ),
          );

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      expect(find.text('Streak: 0  •  Level 1'), findsOneWidget);

      // Tick the habit done -> SnackBar with Undo appears and streak becomes 1.
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      expect(find.text('Streak: 1  •  Level 1'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Tap Undo -> completion and streak revert immediately.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(find.text('Streak: 0  •  Level 1'), findsOneWidget);
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });

    testWidgets('shows milestone celebration when crossing 7-day streak',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final start = DateTime(today.year, today.month, today.day - 6);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              id: const Value('h-streak'),
              name: 'Daily code',
              startDate: start,
            ),
          );

      // Seed 6 prior consecutive completed days (today-6 .. today-1).
      for (var i = 0; i < 6; i++) {
        final day = DateTime(start.year, start.month, start.day + i);
        await fakeTasks.add('Daily code', date: day, habitId: 'h-streak');
        await fakeTasks.setDone('$i', true);
      }

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      // Tick day 7 -> crosses 7-day streak AND Level 2.
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      expect(find.text('Streak: 7  •  Level 2'), findsOneWidget);
      expect(
        find.text('Daily code: 7-day streak! 🔥 Level up — Level 2!'),
        findsOneWidget,
      );
      expect(find.text('Undo'), findsOneWidget);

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

      // Weekday chips are enabled when creating a new habit, with no lock caption.
      final addChips = tester.widgetList<FilterChip>(find.byType(FilterChip));
      expect(addChips.length, 7);
      expect(addChips.every((c) => c.onSelected != null), isTrue);
      expect(
        find.text("Schedule can't be changed after a habit is created"),
        findsNothing,
      );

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

    testWidgets(
        'editing a habit updates name in place and locks weekdays/history',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final start = DateTime(today.year, today.month, today.day - 6);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              id: const Value('h-edit'),
              name: 'Old name',
              weekdays: const Value('12345'),
              startDate: start,
            ),
          );
      // Record a past completion on a guaranteed weekday so both weekend days
      // in this 7-day window remain rest days.
      final completedWeekday = [
        for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i),
      ].firstWhere((d) => d.weekday <= 5);
      await fakeTasks.add('Old name', date: completedWeekday, habitId: 'h-edit');
      await fakeTasks.setDone('0', true);

      await tester.pumpWidget(_buildTestApp(db: db, fakeTasks: fakeTasks));
      await tester.pumpAndSettle();

      expect(find.text('Old name'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit habit'));
      await tester.pumpAndSettle();

      expect(find.text('Edit habit'), findsOneWidget);
      expect(
        find.text("Schedule can't be changed after a habit is created"),
        findsOneWidget,
      );

      // All 7 weekday chips are visible (Mon–Fri selected, Sat–Sun unselected)
      // and disabled in edit mode.
      final editChips =
          tester.widgetList<FilterChip>(find.byType(FilterChip)).toList();
      expect(editChips.length, 7);
      expect(editChips.every((c) => c.onSelected == null), isTrue);
      expect(
        editChips.map((c) => c.selected).toList(),
        [true, true, true, true, true, false, false],
      );

      await tester.enterText(find.byType(TextField), 'New name');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('New name'), findsOneWidget);
      expect(find.text('Old name'), findsNothing);
      // Only a single habit card exists (updated in place, not duplicated).
      expect(find.byType(Card), findsOneWidget);

      // Opening history confirms weekdays ('12345' -> 2 weekend rest days in a
      // 7-day window) and past completion are untouched.
      await tester.tap(find.text('New name'));
      await tester.pumpAndSettle();
      expect(find.byType(HabitDetailScreen), findsOneWidget);
      final detail = tester.widget<HabitDetailScreen>(
        find.byType(HabitDetailScreen),
      );
      expect(detail.habit.weekdays, '12345');
      expect(find.textContaining('Completed: 1'), findsOneWidget);
      expect(find.textContaining('Rest: 2'), findsOneWidget);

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

    testWidgets(
        'midnight reset timer ensures a new day task while HabitsScreen stays mounted',
        (tester) async {
      final db = _createMemoryDb();
      final fakeTasks = FakeTasks();
      var fakeNow = DateTime(2026, 12, 30, 23, 59, 30);

      await db.into(db.habits).insert(
            HabitsCompanion.insert(
              id: const Value('h-midnight'),
              name: 'Stretch',
              startDate: DateTime(2026, 12, 30),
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
            habitClockProvider.overrideWithValue(() => fakeNow),
          ],
          child: const MaterialApp(home: HabitsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Mark Dec 30 done.
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(find.text('Streak: 1  •  Level 1'), findsOneWidget);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

      // Advance simulated clock across midnight without unmounting HabitsScreen.
      fakeNow = DateTime(2026, 12, 31, 0, 0, 30);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();

      // Timer fired ensureTodayInstance for Dec 31 and rebuilt the tile:
      // checkbox is now enabled & unchecked for Dec 31, while streak 1 holds
      // inside the grace window.
      final dec31Checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(dec31Checkbox.onChanged, isNotNull);
      expect(dec31Checkbox.value, isFalse);
      expect(find.text('Streak: 1  •  Level 1'), findsOneWidget);

      // Ticking the new Dec 31 task increases streak to 2.
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(find.text('Streak: 2  •  Level 1'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    });
  });
}
