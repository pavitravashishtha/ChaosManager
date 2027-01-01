import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import '../../data/database.dart';
import 'habits_repository.dart';

/// Summary of streak, 30-day completion rate, and lifetime total across all
/// active habits.
class HabitStatsScreen extends ConsumerWidget {
  const HabitStatsScreen({super.key, this.now});

  /// Overrides the current time (for tests). Defaults to `DateTime.now()`.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitsAsync = ref.watch(habitsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Habit stats')),
      body: habitsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error loading habits: $error')),
        data: (habits) {
          if (habits.isEmpty) {
            return const Center(child: Text('No active habits yet.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: habits.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _HabitStatsRow(
              habit: habits[index],
              now: now,
            ),
          );
        },
      ),
    );
  }
}

class _HabitStatsRow extends ConsumerWidget {
  const _HabitStatsRow({required this.habit, this.now});

  final Habit habit;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(habitTasksStreamProvider(habit.id)).asData?.value ??
        const <TaskItem>[];
    final repo = ref.read(habitsRepositoryProvider);
    final stats = repo.summaryStatsFor(habit, tasks, now: now);
    final rate = stats.completionRate30Days;
    final rateText = rate == null ? '—' : '${rate.round()}%';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              habit.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Current: ${stats.currentStreak}'),
                Text('Best: ${stats.bestStreak}'),
                Text('30d rate: $rateText'),
                Text('Total: ${stats.totalCompletions}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
