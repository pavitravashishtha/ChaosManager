import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';
import 'habit_detail_screen.dart';
import 'habit_stats_screen.dart';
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
  late DateTime _lastSeenDay;
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _lastSeenDay = ref.read(habitClockProvider)();
    // Thin wiring only: the decision logic lives in habits_repository.dart.
    _dayCheckTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _onDayCheckTick(ref.read(habitClockProvider)()),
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
    final result = await showDialog<_HabitFormInput>(
      context: context,
      builder: (context) => const _HabitFormDialog(),
    );
    if (result == null || !mounted) return;

    await ref.read(habitsRepositoryProvider).addHabit(
          name: result.name,
          weekdays: result.weekdays,
        );
  }

  Future<void> _showEditHabitDialog(Habit habit) async {
    final result = await showDialog<_HabitFormInput>(
      context: context,
      builder: (context) => _HabitFormDialog(initialHabit: habit),
    );
    if (result == null || !mounted) return;

    await ref.read(habitsRepositoryProvider).updateHabit(
          habit.id,
          name: result.name,
        );
  }

  Future<void> _confirmArchiveHabit(Habit habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive habit'),
        content: const Text(
          "Archive this habit? It'll stop showing up, but its history is kept.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref.read(habitsRepositoryProvider).archiveHabit(habit.id);
  }

  @override
  Widget build(BuildContext context) {
    final habitsAsync = _showArchived
        ? ref.watch(archivedHabitsStreamProvider)
        : ref.watch(habitsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_showArchived ? 'Archived habits' : 'Habits'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart),
            tooltip: 'Habit stats',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const HabitStatsScreen(),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _showArchived = !_showArchived),
            icon: Icon(
              _showArchived ? Icons.list : Icons.archive_outlined,
            ),
            label: Text(_showArchived ? 'Active' : 'Archived'),
          ),
        ],
      ),
      body: habitsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error loading habits: $error')),
        data: (habits) {
          if (!_showArchived) {
            _ensureTodayForHabits(habits, ref.read(habitClockProvider)());
          }

          if (habits.isEmpty) {
            return Center(
              child: Text(
                _showArchived
                    ? 'No archived habits.'
                    : 'No habits yet. Tap + to add one.',
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: habits.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final habit = habits[index];
              if (_showArchived) {
                return _ArchivedHabitTile(habit: habit);
              }
              return _HabitTile(
                habit: habit,
                onEdit: () => _showEditHabitDialog(habit),
                onArchive: () => _confirmArchiveHabit(habit),
              );
            },
          );
        },
      ),
      floatingActionButton: _showArchived
          ? null
          : FloatingActionButton(
              onPressed: _showAddHabitDialog,
              tooltip: 'Add habit',
              child: const Icon(Icons.add),
            ),
    );
  }
}

class _HabitTile extends ConsumerWidget {
  const _HabitTile({
    required this.habit,
    required this.onEdit,
    required this.onArchive,
  });

  final Habit habit;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  bool _isSameCalendarDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(habitTasksStreamProvider(habit.id));
    final now = ref.read(habitClockProvider)();

    final tasks = tasksAsync.asData?.value ?? const <TaskItem>[];

    TaskItem? todayTask;
    for (final task in tasks) {
      if (_isSameCalendarDay(task.date, now)) {
        todayTask = task;
        break;
      }
    }

    final stats = habitStatsFor(habit, tasks, now: now);
    final streak = stats.streak;
    final level = stats.level;
    final dueToday = ref.read(habitsRepositoryProvider).isDueOn(habit, now);

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 8, right: 4),
        leading: Checkbox(
          value: todayTask?.done ?? false,
          onChanged: todayTask == null
              ? null
              : (checked) {
                  final task = todayTask!;
                  final previousValue = task.done;
                  final newValue = checked ?? false;
                  final repo = ref.read(habitsRepositoryProvider);
                  repo.setTaskDone(task.id, newValue);

                  String? celebration;
                  if (newValue && !previousValue) {
                    final projectedTasks = [
                      for (final t in tasks)
                        if (t.id == task.id)
                          TaskItem(
                            id: t.id,
                            title: t.title,
                            done: true,
                            date: t.date,
                            habitId: t.habitId,
                          )
                        else
                          t,
                    ];
                    final nextStats =
                        habitStatsFor(habit, projectedTasks, now: now);
                    celebration = celebrationMessage(
                      habitName: habit.name,
                      previousStreak: stats.streak,
                      newStreak: nextStats.streak,
                      previousCompletions: stats.totalDone,
                      newCompletions: nextStats.totalDone,
                    );
                  }

                  final messenger = ScaffoldMessenger.of(context);
                  messenger.hideCurrentSnackBar();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        celebration ??
                            (newValue
                                ? 'Marked "${habit.name}" done'
                                : 'Unmarked "${habit.name}"'),
                      ),
                      action: SnackBarAction(
                        label: 'Undo',
                        onPressed: () =>
                            repo.setTaskDone(task.id, previousValue),
                      ),
                    ),
                  );
                },
        ),
        title: Text(
          habit.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HabitDetailScreen(habit: habit),
          ),
        ),
        subtitle: Text(
          dueToday
              ? 'Streak: $streak  •  Level $level'
              : 'Rest day  •  Streak: $streak  •  Level $level',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit habit',
              visualDensity: VisualDensity.compact,
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.archive_outlined),
              tooltip: 'Archive habit',
              visualDensity: VisualDensity.compact,
              onPressed: onArchive,
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchivedHabitTile extends ConsumerWidget {
  const _ArchivedHabitTile({required this.habit});

  final Habit habit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(habitTasksStreamProvider(habit.id)).asData?.value ??
        const <TaskItem>[];
    final anchor = habit.endDate ?? DateTime.now();
    final stats = habitStatsFor(habit, tasks, now: anchor);

    return Card(
      child: ListTile(
        title: Text(habit.name),
        subtitle: Text(
          'Streak: ${stats.streak}  •  Level ${stats.level}  •  '
          'Total: ${stats.totalDone}',
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HabitDetailScreen(habit: habit),
          ),
        ),
      ),
    );
  }
}

class _HabitFormInput {
  const _HabitFormInput({required this.name, required this.weekdays});

  final String name;
  final String weekdays;
}

class _HabitFormDialog extends StatefulWidget {
  const _HabitFormDialog({this.initialHabit});

  final Habit? initialHabit;

  @override
  State<_HabitFormDialog> createState() => _HabitFormDialogState();
}

class _HabitFormDialogState extends State<_HabitFormDialog> {
  late final TextEditingController _nameController;
  late final Set<int> _selectedWeekdays;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  bool get _isEditing => widget.initialHabit != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialHabit;
    _nameController = TextEditingController(text: initial?.name ?? '');
    if (initial == null) {
      _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};
    } else {
      final parsed = <int>{};
      for (var day = 1; day <= 7; day++) {
        if (initial.weekdays.contains(day.toString())) {
          parsed.add(day);
        }
      }
      _selectedWeekdays = parsed.isEmpty ? {1, 2, 3, 4, 5, 6, 7} : parsed;
    }
  }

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
    Navigator.of(context).pop(_HabitFormInput(name: name, weekdays: weekdays));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(_isEditing ? 'Edit habit' : 'Add habit'),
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
                  onSelected: _isEditing
                      ? null
                      : (selected) {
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
          if (_isEditing) ...[
            const SizedBox(height: 8),
            Text(
              "Schedule can't be changed after a habit is created",
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(_isEditing ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
