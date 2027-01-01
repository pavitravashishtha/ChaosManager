import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';
import 'habits_repository.dart';
import 'streak_logic.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  /// Keys from [dayKeyFor] (habit id + calendar day) already ensured.
  final Set<String> _ensuredDayKeys = {};
  Timer? _dayCheckTimer;
  DateTime _lastSeenDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Thin wiring only: the decision logic lives in habits_repository.dart.
    _dayCheckTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _onDayCheckTick(DateTime.now()),
    );
  }

  @override
  void dispose() {
    _dayCheckTimer?.cancel();
    super.dispose();
  }

  void _onDayCheckTick(DateTime now) {
    if (!mounted) return;
    final habits = ref.read(habitsStreamProvider).asData?.value;
    if (habits != null) _ensureTodayForHabits(habits, now);
    if (hasCalendarDayChanged(_lastSeenDay, now)) {
      // Rebuild tiles so "today" (checkbox, rest-day label) moves forward.
      setState(() => _lastSeenDay = now);
    }
  }

  void _ensureTodayForHabits(List<Habit> habits, DateTime now) {
    final pending = habitsNeedingEnsure(habits, _ensuredDayKeys, now);
    if (pending.isEmpty) return;
    _ensuredDayKeys.addAll(pending.map((h) => dayKeyFor(h, now)));

    Future.microtask(() async {
      if (!mounted) return;
      final repo = ref.read(habitsRepositoryProvider);
      for (final habit in pending) {
        await repo.ensureTodayInstance(habit, now: now);
      }
    });
  }

  Future<void> _showAddHabitDialog() async {
    final result = await showDialog<_NewHabitInput>(
      context: context,
      builder: (context) => const _AddHabitDialog(),
    );
    if (result == null || !mounted) return;

    await ref.read(habitsRepositoryProvider).addHabit(
          name: result.name,
          weekdays: result.weekdays,
        );
  }

  @override
  Widget build(BuildContext context) {
    final habitsAsync = ref.watch(habitsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Habits')),
      body: habitsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error loading habits: $error')),
        data: (habits) {
          _ensureTodayForHabits(habits, DateTime.now());

          if (habits.isEmpty) {
            return const Center(
              child: Text('No habits yet. Tap + to add one.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: habits.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              return _HabitTile(habit: habits[index]);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddHabitDialog,
        tooltip: 'Add habit',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _HabitTile extends ConsumerWidget {
  const _HabitTile({required this.habit});

  final Habit habit;

  bool _isSameCalendarDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(habitTasksStreamProvider(habit.id));
    final completionDatesAsync =
        ref.watch(habitCompletionDatesProvider(habit.id));
    final now = DateTime.now();

    final tasks = tasksAsync.asData?.value ?? const <TaskItem>[];
    final completionDates =
        completionDatesAsync.asData?.value ?? const <DateTime>[];

    TaskItem? todayTask;
    for (final task in tasks) {
      if (_isSameCalendarDay(task.date, now)) {
        todayTask = task;
        break;
      }
    }

    final totalDone = tasks.where((t) => t.done).length;
    final streak = calculateCurrentStreak(
      completionDates,
      restDays: restDaysForHabit(habit, completionDates, now: now),
      now: now,
    );
    final level = calculateLevel(totalDone);
    final dueToday = ref.read(habitsRepositoryProvider).isDueOn(habit, now);

    return Card(
      child: ListTile(
        leading: Checkbox(
          value: todayTask?.done ?? false,
          onChanged: todayTask == null
              ? null
              : (checked) {
                  ref
                      .read(habitsRepositoryProvider)
                      .setTaskDone(todayTask!.id, checked ?? false);
                },
        ),
        title: Text(habit.name),
        subtitle: Text(
          dueToday
              ? 'Streak: $streak  •  Level $level'
              : 'Rest day  •  Streak: $streak  •  Level $level',
        ),
      ),
    );
  }
}

class _NewHabitInput {
  const _NewHabitInput({required this.name, required this.weekdays});

  final String name;
  final String weekdays;
}

class _AddHabitDialog extends StatefulWidget {
  const _AddHabitDialog();

  @override
  State<_AddHabitDialog> createState() => _AddHabitDialogState();
}

class _AddHabitDialogState extends State<_AddHabitDialog> {
  final _nameController = TextEditingController();
  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final sorted = _selectedWeekdays.toList()..sort();
    final weekdays = sorted.join();
    Navigator.of(context).pop(_NewHabitInput(name: name, weekdays: weekdays));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Add habit'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Habit name',
              hintText: 'e.g. Morning run',
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  label: Text(_dayLabels[day - 1]),
                  selected: _selectedWeekdays.contains(day),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedWeekdays.add(day);
                      } else if (_selectedWeekdays.length > 1) {
                        _selectedWeekdays.remove(day);
                      }
                    });
                  },
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
