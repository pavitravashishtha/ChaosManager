import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import 'day_planner.dart';
import 'drift_schedule.dart';
import 'scheduler.dart';
import 'scheduler_screen.dart';
import 'slot_dialog.dart';

/// Preview of a timed plan. Nothing here is saved yet.
class DayPlanScreen extends ConsumerStatefulWidget {
  const DayPlanScreen({super.key});

  @override
  ConsumerState<DayPlanScreen> createState() => _DayPlanScreenState();
}

class _DayPlanScreenState extends ConsumerState<DayPlanScreen> {
  final _slots = <FixedSlot>[];
  final _habits = <PlannedHabit>[];
  final _chosen = <String>{};
  List<ScheduleTask> _tasks = [];
  DayPlan? _plan;
  int _nextHabit = 0;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final now = DateTime.now();
    final input = await DriftSchedule(ref.read(databaseProvider))
        .load(DateTime(now.year, now.month, now.day));
    if (!mounted) return;

    setState(() {
      _tasks = input.tasks;
      _chosen.retainAll(input.tasks.map((t) => t.id));
      _plan = null;
    });
  }

  /// Any change makes the old plan out of date.
  void _change(VoidCallback change) => setState(() {
        change();
        _plan = null;
      });

  Future<void> _add({required bool isHabit}) async {
    final input = await showDialog<SlotInput>(
      context: context,
      builder: (_) => SlotDialog(isHabit: isHabit),
    );
    if (!mounted || input == null) return;

    _change(() {
      if (isHabit) {
        _habits.add(PlannedHabit('habit${_nextHabit++}', input.title,
            input.minutes, input.start,
            weekdays: input.days));
      } else {
        _slots.add(FixedSlot(input.title, input.start, input.end,
            weekdays: input.days));
      }
    });
  }

  void _propose() {
    final now = DateTime.now();
    setState(() {
      _plan = planDays(
        _tasks.where((t) => _chosen.contains(t.id)).toList(),
        _slots,
        date: now,
        fromMinute: now.hour * 60 + now.minute,
        habits: _habits,
      );
    });
  }

  String _days(Set<int> days) => days.length == 7
      ? 'Every day'
      : [
          for (var d = 1; d <= 7; d++)
            if (days.contains(d)) dayNames[d - 1],
        ].join(', ');

  Widget _heading(String text, {Widget? action}) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.titleMedium),
            ),
            ?action,
          ],
        ),
      );

  Widget _entry(String title, String details, VoidCallback onDelete) =>
      ListTile(
        title: Text(title),
        subtitle: Text(details),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Remove',
          onPressed: onDelete,
        ),
      );

  List<Widget> _result(DayPlan plan) {
    final dates = MaterialLocalizations.of(context);
    final rows = <Widget>[];
    DateTime? day;

    for (final s in plan.sessions) {
      if (s.day != day) {
        day = s.day;
        rows.add(_heading(dates.formatMediumDate(s.day)));
      }
      rows.add(ListTile(
        dense: true,
        leading: Icon(s.isHabit ? Icons.repeat : Icons.check_box_outlined),
        title: Text(s.title),
        subtitle: s.moved ? const Text('Moved from its usual time') : null,
        trailing: Text('${clock(s.start)}–${clock(s.start + s.minutes)}'),
      ));
    }

    return [
      ...rows,
      if (rows.isEmpty) const ListTile(title: Text('Nothing to plan')),
      for (final w in plan.warnings)
        ListTile(
          leading: const Icon(Icons.warning_amber),
          title: Text(w.title),
          subtitle: Text('${w.unplannedMinutes} minutes do not fit'),
        ),
      for (final h in plan.skippedHabits)
        ListTile(
          leading: const Icon(Icons.warning_amber),
          title: Text(_habits.firstWhere((x) => x.id == h.habitId).title),
          subtitle: Text('No room on ${dates.formatMediumDate(h.day)}'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan my day'),
        actions: [
          TextButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SchedulerScreen()),
              );
              if (mounted) await _loadTasks();
            },
            child: const Text('Deadline plan'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _heading(
            'Fixed slots',
            action: TextButton(
              onPressed: () => _add(isHabit: false),
              child: const Text('Add slot'),
            ),
          ),
          for (final s in _slots)
            _entry(
              s.title,
              '${clock(s.start)}–${clock(s.end)} · ${_days(s.weekdays)}',
              () => _change(() => _slots.remove(s)),
            ),
          _heading(
            'Habits',
            action: TextButton(
              onPressed: () => _add(isHabit: true),
              child: const Text('Add habit time'),
            ),
          ),
          for (final h in _habits)
            _entry(
              h.title,
              '${clock(h.preferredStart)} · ${h.minutes} min · '
              '${_days(h.weekdays)}',
              () => _change(() => _habits.remove(h)),
            ),
          _heading('Tasks'),
          if (_tasks.isEmpty)
            const Text('Give a task an estimate in Details to see it here.'),
          for (final t in _tasks)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(t.title),
              subtitle: Text('${t.minutes} min'),
              value: _chosen.contains(t.id),
              onChanged: (on) => _change(
                () => on == true ? _chosen.add(t.id) : _chosen.remove(t.id),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _propose, child: const Text('Propose plan')),
          if (plan != null) ..._result(plan),
        ],
      ),
    );
  }
}
