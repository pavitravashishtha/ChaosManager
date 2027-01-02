import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import 'drift_schedule.dart';
import 'scheduler.dart';

class SchedulerScreen extends ConsumerStatefulWidget {
  const SchedulerScreen({super.key});

  @override
  ConsumerState<SchedulerScreen> createState() => _SchedulerScreenState();
}

class _SchedulerScreenState extends ConsumerState<SchedulerScreen> {
  // Not saved yet: the database has no place for these settings.
  int _freeMinutes = 120;
  final _restDays = <int>{};

  Plan? _plan;
  int _withoutEstimate = 0;
  int _missedMinutes = 0;

  DriftSchedule get _schedule => DriftSchedule(ref.read(databaseProvider));

  Future<void> _propose() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final input =
        await _schedule.load(today, nowMinute: now.hour * 60 + now.minute);
    if (!mounted) return;

    setState(() {
      _withoutEstimate = input.withoutEstimate;
      _missedMinutes = input.missed.values.fold(0, (sum, m) => sum + m);
      _plan = makePlan(
        input.tasks,
        today: today,
        freeMinutesPerDay: _freeMinutes,
        restDays: _restDays,
        busy: input.busy,
      );
    });
  }

  Future<void> _approve(Plan plan) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _plan = null); // Stops a second tap saving it twice.
    final now = DateTime.now();
    await _schedule.save(
      plan.sessions,
      today: DateTime(now.year, now.month, now.day),
      nowMinute: now.hour * 60 + now.minute,
    );
    messenger.showSnackBar(const SnackBar(content: Text('Plan saved')));
  }

  /// Changing a setting makes the old proposal out of date.
  void _change(VoidCallback change) => setState(() {
        change();
        _plan = null;
      });

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final dates = MaterialLocalizations.of(context);
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Scaffold(
      appBar: AppBar(title: const Text('Scheduler')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Free time per day: $_freeMinutes minutes'),
          Slider(
            value: _freeMinutes.toDouble(),
            min: 30,
            max: 480,
            divisions: 15,
            label: '$_freeMinutes min',
            onChanged: (v) => _change(() => _freeMinutes = v.round()),
          ),
          const Text('Rest days'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var day = 1; day <= 7; day++)
                FilterChip(
                  label: Text(dayNames[day - 1]),
                  selected: _restDays.contains(day),
                  onSelected: (on) => _change(
                    () => on ? _restDays.add(day) : _restDays.remove(day),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _propose, child: const Text('Propose plan')),
          if (plan != null) ...[
            const SizedBox(height: 16),
            if (_missedMinutes > 0)
              Text('Missed minutes to plan again: $_missedMinutes'),
            if (_withoutEstimate > 0)
              Text('Tasks left out for lack of an estimate: '
                  '$_withoutEstimate'),
            for (final w in plan.warnings)
              ListTile(
                leading: const Icon(Icons.warning_amber),
                title: Text(w.title),
                subtitle: Text(
                  w.pastDeadline
                      ? 'The deadline has passed. Choose a later one.'
                      : '${w.unplannedMinutes} minutes do not fit. Choose a '
                          'later deadline or a smaller scope.',
                ),
              ),
            if (plan.sessions.isEmpty)
              const ListTile(title: Text('Nothing new to plan'))
            else ...[
              for (final s in plan.sessions)
                ListTile(
                  title: Text(s.title),
                  subtitle: Text(
                    '${dates.formatMediumDate(s.day)} · ${s.minutes} min',
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => setState(() => _plan = null),
                    child: const Text('Reject'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => _approve(plan),
                    child: const Text('Approve'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}
