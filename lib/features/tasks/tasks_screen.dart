import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import 'calendar.dart';
import 'month_grid.dart';
import 'tags_screen.dart';
import 'task_tags_dialog.dart';
import 'tasks_providers.dart';
import 'text_dialog.dart';

enum _View { today, week, month, all }

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final _title = TextEditingController();
  final _focus = FocusNode();
  _View _view = _View.today;

  /// The day picked in the week or month view. New tasks go on it.
  late DateTime _selected = _today;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _waitForMidnight();
  }

  /// Redraws when the day changes, so Today stays correct.
  void _waitForMidnight() {
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), () {
      setState(() {});
      _waitForMidnight();
    });
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  DateTime? get _newTaskDate => switch (_view) {
        _View.today => _today,
        _View.week || _View.month => _selected,
        _View.all => null,
      };

  Future<void> _add() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;

    final date = _newTaskDate;
    _title.clear();
    _focus.requestFocus(); // Ready for the next task.
    await ref
        .read(driftTasksProvider)
        .add(title, date: date);
  }

  Future<void> _edit(TaskItem task) async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => TextDialog(title: 'Edit task', text: task.title),
    );
    if (!mounted || title == null || title.isEmpty) return;

    await ref.read(driftTasksProvider).rename(task.id, title);
  }

  Future<void> _delete(TaskItem task) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text(task.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;

    await ref.read(driftTasksProvider).delete(task.id);
  }

  Future<void> _pickDate(TaskItem task) async {
    final tasks = ref.read(driftTasksProvider);
    final date = await showDatePicker(
      context: context,
      initialDate: task.date ?? _today,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null) return;

    await tasks.setDate(task.id, date);
  }

  void _menu(String choice, TaskItem task) {
    switch (choice) {
      case 'date':
        _pickDate(task);
      case 'noDate':
        ref.read(driftTasksProvider).setDate(task.id, null);
      case 'tags':
        showDialog<void>(
          context: context,
          builder: (_) => TaskTagsDialog(task),
        );
      case 'delete':
        _delete(task);
    }
  }

  Widget _tile(TaskItem task) {
    final chosen = ref.watch(taskTagIdsProvider(task.id)).value ?? {};
    // Deleted tags are not in this list, so their names disappear.
    final names = [
      for (final tag in ref.watch(allTagsProvider).value ?? [])
        if (chosen.contains(tag.id)) tag.name,
    ];
    final details = [
      if (_view == _View.all && task.date != null)
        MaterialLocalizations.of(context).formatMediumDate(task.date!),
      ...names,
    ];

    return ListTile(
      leading: Checkbox(
        value: task.done,
        onChanged: (done) =>
            ref.read(driftTasksProvider).setDone(task.id, done ?? false),
      ),
      title: Text(
        task.title,
        style: task.done
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: details.isEmpty ? null : Text(details.join(', ')),
      onTap: () => _edit(task),
      trailing: PopupMenuButton<String>(
        tooltip: 'Task options',
        onSelected: (choice) => _menu(choice, task),
        itemBuilder: (_) => [
          // A habit task's date belongs to its habit.
          if (task.habitId == null)
            const PopupMenuItem(value: 'date', child: Text('Set date')),
          if (task.habitId == null && task.date != null)
            const PopupMenuItem(value: 'noDate', child: Text('Remove date')),
          const PopupMenuItem(value: 'tags', child: Text('Choose tags')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }

  /// Moves one week or one month back (-1) or forward (1).
  void _move(int step) => setState(() {
        if (_view == _View.week) {
          _selected = DateTime(
              _selected.year, _selected.month, _selected.day + 7 * step);
          return;
        }
        final month = DateTime(_selected.year, _selected.month + step);
        final isThisMonth =
            month.year == _today.year && month.month == _today.month;
        _selected = isThisMonth ? _today : month;
      });

  Widget _header(String label) => Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Previous',
            onPressed: () => _move(-1),
          ),
          Expanded(child: Text(label, textAlign: TextAlign.center)),
          TextButton(
            onPressed: () => setState(() => _selected = _today),
            child: const Text('Today'),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Next',
            onPressed: () => _move(1),
          ),
        ],
      );

  Widget _list(List<TaskItem> items, String emptyText) => items.isEmpty
      ? Center(child: Text(emptyText))
      : ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, i) => _tile(items[i]),
        );

  Widget _week(List<TaskItem> items) {
    final dates = MaterialLocalizations.of(context);
    final days = weekDays(_selected);

    return Column(
      children: [
        _header('${dates.formatMediumDate(days.first)} – '
            '${dates.formatMediumDate(days.last)}'),
        Expanded(
          child: ListView(
            children: [
              for (final day in days) ...[
                // Tap a day to add new tasks to it.
                ListTile(
                  dense: true,
                  selected: day == _selected,
                  selectedTileColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  title: Text(dates.formatMediumDate(day)),
                  onTap: () => setState(() => _selected = day),
                ),
                for (final task in items.where((t) => t.date == day))
                  _tile(task),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _month(List<TaskItem> items) {
    final dates = MaterialLocalizations.of(context);
    final counts = <DateTime, int>{};
    for (final date in items.map((t) => t.date).nonNulls) {
      counts[date] = (counts[date] ?? 0) + 1;
    }
    final onDay = items.where((t) => t.date == _selected).toList();

    return Column(
      children: [
        _header(dates.formatMonthYear(_selected)),
        Expanded(
          // One scrolling list, so the calendar fits on small screens.
          child: ListView(
            children: [
              MonthGrid(
                selected: _selected,
                today: _today,
                counts: counts,
                onSelect: (day) => setState(() => _selected = day),
              ),
              const Divider(),
              if (onDay.isEmpty)
                const Center(child: Text('Nothing for this day'))
              else
                for (final task in onDay) _tile(task),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _view == _View.today
        ? ref.watch(dayTasksProvider(_today))
        : ref.watch(allTasksProvider);
    final date = _newTaskDate;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _title,
                  focusNode: _focus,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(
                    labelText: _view == _View.week || _view == _View.month
                        ? 'New task for '
                            '${MaterialLocalizations.of(context).formatMediumDate(date!)}'
                        : 'New task',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.add),
                      tooltip: 'Add task',
                      onPressed: _add,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.label_outline),
                tooltip: 'Tags',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TagsScreen()),
                ),
              ),
            ],
          ),
        ),
        SegmentedButton<_View>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _View.today, label: Text('Today')),
            ButtonSegment(value: _View.week, label: Text('Week')),
            ButtonSegment(value: _View.month, label: Text('Month')),
            ButtonSegment(value: _View.all, label: Text('All')),
          ],
          selected: {_view},
          onSelectionChanged: (choice) => setState(() => _view = choice.first),
        ),
        Expanded(
          child: tasks.when(
            data: (items) => switch (_view) {
              _View.today => _list(items, 'Nothing for today'),
              _View.week => _week(items),
              _View.month => _month(items),
              _View.all => _list(items, 'No tasks yet'),
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Could not load tasks: $e')),
          ),
        ),
      ],
    );
  }
}
