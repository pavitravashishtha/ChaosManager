import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import 'calendar.dart';
import 'drift_tasks.dart';
import 'month_grid.dart';
import 'progress_bar.dart';
import 'tags_screen.dart';
import 'task_details_dialog.dart';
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
      case 'details':
        if (task is TaskEntry) _details(task);
      case 'subtask':
        _addSubtask(task);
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

  String _period(TaskItem task) =>
      task is TaskEntry ? task.goalPeriod : 'day';

  String? _parent(TaskItem task) => task is TaskEntry ? task.parentId : null;

  Future<void> _addSubtask(TaskItem task) async {
    final tasks = ref.read(driftTasksProvider);
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const TextDialog(title: 'New subtask'),
    );
    if (title == null || title.isEmpty) return;

    await tasks.addSubtask(task.id, title);
  }

  Future<void> _details(TaskEntry task) async {
    final tasks = ref.read(driftTasksProvider);
    final details = await showDialog<TaskDetails>(
      context: context,
      builder: (_) => TaskDetailsDialog(task),
    );
    if (details == null) return;

    await tasks.setDetails(
      task.id,
      deadline: details.deadline,
      estimateMinutes: details.minutes,
      priority: details.priority,
    );
  }

  Future<void> _addGoal(String period) async {
    final tasks = ref.read(driftTasksProvider);
    final day = _selected;
    final title = await showDialog<String>(
      context: context,
      builder: (_) => TextDialog(title: 'New ${period}ly goal'),
    );
    if (title == null || title.isEmpty) return;

    await tasks.addGoal(title, period, day);
  }

  Widget _progress(String label, List<TaskItem> items, {Widget? action}) =>
      ProgressBar(
        label: label,
        done: items.where((t) => t.done).length,
        total: items.length,
        action: action,
      );

  /// The goals of the week or month that contains the selected day.
  List<Widget> _goals(String period, List<TaskItem> items) {
    final start = DriftTasks.goalStart(period, _selected);
    final goals = items
        .where((t) => _period(t) == period && t.date == start)
        .toList();

    return [
      _progress(
        period == 'week' ? 'Weekly goals' : 'Monthly goals',
        goals,
        action: TextButton(
          onPressed: () => _addGoal(period),
          child: const Text('Add goal'),
        ),
      ),
      for (final goal in goals) _tile(goal),
      const Divider(),
    ];
  }

  /// A task, followed by its subtasks.
  Widget _tile(TaskItem task) {
    final subtasks = [
      for (final t in ref.watch(allTasksProvider).value ?? <TaskItem>[])
        if (_parent(t) == task.id) t,
    ];
    if (subtasks.isEmpty) return _row(task);

    return Column(
      children: [
        _row(task),
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Column(
            children: [
              _progress('Subtasks', subtasks),
              for (final subtask in subtasks) _row(subtask),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(TaskItem task) {
    final chosen = ref.watch(taskTagIdsProvider(task.id)).value ?? {};
    // Deleted tags are not in this list, so their names disappear.
    final names = [
      for (final tag in ref.watch(allTagsProvider).value ?? [])
        if (chosen.contains(tag.id)) tag.name,
    ];
    final period = _period(task);
    // A goal belongs to its week or month, and a habit task to its habit.
    final isSubtask = _parent(task) != null;
    final canMove = task.habitId == null && period == 'day' && !isSubtask;
    final details = [
      if (_view == _View.all && period != 'day') '${period}ly goal',
      if (_view == _View.all && task.date != null)
        MaterialLocalizations.of(context).formatMediumDate(task.date!),
      if (task is TaskEntry && task.deadline != null)
        'Due ${MaterialLocalizations.of(context).formatMediumDate(task.deadline!)}',
      if (task is TaskEntry && task.startMinute != null)
        'Starts ${TimeOfDay(hour: task.startMinute! ~/ 60, minute: task.startMinute! % 60).format(context)}',
      if (task is TaskEntry && task.estimateMinutes != null)
        '${task.estimateMinutes} min',
      if (task is TaskEntry && task.priority == 2) 'Medium priority',
      if (task is TaskEntry && task.priority == 3) 'High priority',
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
          const PopupMenuItem(value: 'details', child: Text('Details')),
          if (!isSubtask)
            const PopupMenuItem(value: 'subtask', child: Text('Add subtask')),
          if (canMove)
            const PopupMenuItem(value: 'date', child: Text('Set date')),
          if (canMove && task.date != null)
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
    final dayTasks = items.where((t) => _period(t) == 'day').toList();

    return Column(
      children: [
        _header('${dates.formatMediumDate(days.first)} – '
            '${dates.formatMediumDate(days.last)}'),
        Expanded(
          child: ListView(
            children: [
              ..._goals('week', items),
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
                for (final task in dayTasks.where((t) => t.date == day))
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
    final dayTasks = items.where((t) => _period(t) == 'day').toList();
    final counts = <DateTime, int>{};
    for (final date in dayTasks.map((t) => t.date).nonNulls) {
      counts[date] = (counts[date] ?? 0) + 1;
    }
    final onDay = dayTasks.where((t) => t.date == _selected).toList();

    return Column(
      children: [
        _header(dates.formatMonthYear(_selected)),
        Expanded(
          // One scrolling list, so the calendar fits on small screens.
          child: ListView(
            children: [
              ..._goals('month', items),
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
              _View.today => Column(
                  children: [
                    if (items.isNotEmpty) _progress('Daily goals', items),
                    Expanded(child: _list(items, 'Nothing for today')),
                  ],
                ),
              _View.week => _week(items),
              _View.month => _month(items),
              _View.all => _list(
                  // Subtasks are shown under their task.
                  items.where((t) => _parent(t) == null).toList(),
                  'No tasks yet',
                ),
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Could not load tasks: $e')),
          ),
        ),
      ],
    );
  }
}
