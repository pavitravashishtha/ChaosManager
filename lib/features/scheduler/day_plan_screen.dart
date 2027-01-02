import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import 'day_planner.dart';
import 'drift_schedule.dart';
import 'habit_time_dialog.dart';
import 'scheduler.dart';
import 'scheduler_screen.dart';
import 'slot_dialog.dart';

/// A timed plan for your day.
class DayPlanScreen extends ConsumerStatefulWidget {
  const DayPlanScreen({super.key});

  @override
  ConsumerState<DayPlanScreen> createState() => _DayPlanScreenState();
}

class _DayPlanScreenState extends ConsumerState<DayPlanScreen> {
  final _slots = <FixedSlot>[];
  List<ScheduleHabit> _habits = [];
  final _chosen = <String>{};
  List<ScheduleTask> _tasks = [];
  DayPlan? _plan;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _loadSlots();
    _loadHabits();
  }

  Future<void> _loadHabits() async {
    final habits = await _store.loadHabits(_today);
    if (!mounted) return;

    setState(() {
      _habits = habits;
      _plan = null;
    });
  }

  Future<void> _setHabitTime(ScheduleHabit habit) async {
    final time = await showDialog<HabitTime>(
      context: context,
      builder: (_) => HabitTimeDialog(
        name: habit.name,
        start: habit.start,
        minutes: habit.minutes,
      ),
    );
    if (!mounted || time == null) return;

    await _store.setHabitTime(habit.id, time.start, time.minutes);
    await _loadHabits();
  }

  DriftSchedule get _store => DriftSchedule(ref.read(databaseProvider));

  Future<void> _loadSlots() async {
    final slots = await _store.loadSlots();
    if (!mounted) return;

    setState(() {
      _slots
        ..clear()
        ..addAll(slots);
      _plan = null;
    });
  }

  Future<void> _removeSlot(FixedSlot slot) async {
    await _store.removeSlot(slot);
    await _loadSlots();
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  int get _nowMinute {
    final now = DateTime.now();
    return now.hour * 60 + now.minute;
  }

  /// Minutes per task that were scheduled but not done.
  Map<String, int> _missed = {};

  Future<void> _loadTasks() async {
    final input = await _store.load(_today, nowMinute: _nowMinute);
    if (!mounted) return;

    setState(() {
      _tasks = input.tasks;
      _missed = input.missed;
      _chosen.retainAll(input.tasks.map((t) => t.id));
      _plan = null;
    });
  }

  /// Any change makes the old plan out of date.
  void _change(VoidCallback change) => setState(() {
        change();
        _plan = null;
      });

  Future<void> _addSlot() async {
    final input = await showDialog<SlotInput>(
      context: context,
      builder: (_) => const SlotDialog(),
    );
    if (!mounted || input == null) return;

    await _store.addSlot(
        FixedSlot(input.title, input.start, input.end, weekdays: input.days));
    await _loadSlots();
  }

  Future<void> _propose() async {
    final input = await _store.load(_today, nowMinute: _nowMinute);
    final habits = await _store.loadHabits(_today);
    if (!mounted) return;

    final now = DateTime.now();
    setState(() {
      _tasks = input.tasks;
      _missed = input.missed;
      _habits = habits;
      _plan = planDays(
        _tasks.where((t) => _chosen.contains(t.id)).toList(),
        _slots,
        date: now,
        fromMinute: now.hour * 60 + now.minute,
        habits: [
          for (final h in habits)
            if (h.start != null && h.minutes != null)
              PlannedHabit(h.id, h.name, h.minutes!, h.start!,
                  weekdays: h.weekdays,
                  from: h.from,
                  until: h.until,
                  doneDays: h.doneDays),
        ],
        booked: input.booked,
      );
    });
  }

  Future<void> _approve(DayPlan plan) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _plan = null); // Stops a second tap saving it twice.
    await _store.saveTimed(plan.sessions,
        today: _today, nowMinute: _nowMinute);
    await _loadTasks();
    messenger.showSnackBar(const SnackBar(content: Text('Plan saved')));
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
          title: Text(_habits.firstWhere((x) => x.id == h.habitId).name),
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
              onPressed: _addSlot,
              child: const Text('Add slot'),
            ),
          ),
          for (final s in _slots)
            _entry(
              s.title,
              '${clock(s.start)}–${clock(s.end)} · ${_days(s.weekdays)}',
              () => _removeSlot(s),
            ),
          _heading('Habits'),
          if (_habits.isEmpty)
            const Text('Add habits on the Habits tab to see them here.'),
          for (final h in _habits)
            ListTile(
              title: Text(h.name),
              subtitle: Text(
                h.start == null || h.minutes == null
                    ? 'Not planned until you set a time'
                    : '${clock(h.start!)} · ${h.minutes} min · '
                        '${_days(h.weekdays)}',
              ),
              trailing: const Icon(Icons.schedule),
              onTap: () => _setHabitTime(h),
            ),
          _heading('Tasks'),
          if (_tasks.isEmpty)
            const Text('Give a task an estimate in Details to see it here.'),
          for (final t in _tasks)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(t.title),
              subtitle: Text(
                _missed.containsKey(t.id)
                    ? '${t.minutes} min · includes ${_missed[t.id]} missed'
                    : '${t.minutes} min',
              ),
              value: _chosen.contains(t.id),
              onChanged: (on) => _change(
                () => on == true ? _chosen.add(t.id) : _chosen.remove(t.id),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _propose, child: const Text('Propose plan')),
          if (plan != null) ...[
            ..._result(plan),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => setState(() => _plan = null),
                  child: const Text('Reject'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: plan.sessions.any((s) => !s.isHabit)
                      ? () => _approve(plan)
                      : null,
                  child: const Text('Approve'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
