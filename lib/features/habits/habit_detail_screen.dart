import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';
import 'habits_repository.dart';

/// Shows a habit's current stats and a colored grid of its recent history.
class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({super.key, required this.habit, this.now});

  final Habit habit;

  /// Overrides the current time (for tests). Defaults to `DateTime.now()`.
  final DateTime? now;

  static const completedColor = Color(0xFF43A047);
  static const missedColor = Color(0xFFE57373);
  static const restColor = Color(0xFF616161);
  static const pendingColor = Color(0xFFB0BEC5);

  static Color colorFor(HabitDayStatus status) => switch (status) {
        HabitDayStatus.completed => completedColor,
        HabitDayStatus.missed => missedColor,
        HabitDayStatus.rest => restColor,
        HabitDayStatus.pending => pendingColor,
      };

  static String dayKey(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return 'history-day-${d.year}-$mm-$dd';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = now ?? DateTime.now();
    final tasks = ref.watch(habitTasksStreamProvider(habit.id)).asData?.value ??
        const <TaskItem>[];
    final completions =
        ref.watch(habitCompletionDatesProvider(habit.id)).asData?.value ??
            const <DateTime>[];

    final stats = habitStatsFor(habit, tasks, now: at);
    final history = buildHabitHistory(habit, completions, now: at);
    int count(HabitDayStatus s) => history.where((d) => d.status == s).length;

    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Habit history')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(habit.name, style: textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('Streak: ${stats.streak}  •  Level ${stats.level}'),
          const SizedBox(height: 24),
          Text(
            'Last ${history.length} ${history.length == 1 ? 'day' : 'days'}',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Completed: ${count(HabitDayStatus.completed)}  •  '
            'Missed: ${count(HabitDayStatus.missed)}  •  '
            'Rest: ${count(HabitDayStatus.rest)}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final day in history)
                Container(
                  key: ValueKey(dayKey(day.date)),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: colorFor(day.status),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _Legend(color: completedColor, label: 'Completed'),
              _Legend(color: missedColor, label: 'Missed'),
              _Legend(color: restColor, label: 'Rest day'),
              _Legend(color: pendingColor, label: 'Today'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
  }
}
