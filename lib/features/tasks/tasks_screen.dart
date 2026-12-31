import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import 'tags_screen.dart';
import 'task_tags_dialog.dart';
import 'tasks_providers.dart';
import 'text_dialog.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final _title = TextEditingController();
  final _focus = FocusNode();
  bool _todayOnly = true;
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

  Future<void> _add() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;

    _title.clear();
    _focus.requestFocus(); // Ready for the next task.
    await ref
        .read(driftTasksProvider)
        .add(title, date: _todayOnly ? _today : null);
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
    final chosen = ref.watch(taskTagLinksProvider).value?[task.id] ?? {};
    // Deleted tags are not in this list, so their names disappear.
    final names = [
      for (final tag in ref.watch(allTagsProvider).value ?? [])
        if (chosen.contains(tag.id)) tag.name,
    ];
    final details = [
      if (!_todayOnly && task.date != null)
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

  @override
  Widget build(BuildContext context) {
    final tasks = _todayOnly
        ? ref.watch(dayTasksProvider(_today))
        : ref.watch(allTasksProvider);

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
                    labelText: 'New task',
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
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Today')),
            ButtonSegment(value: false, label: Text('All')),
          ],
          selected: {_todayOnly},
          onSelectionChanged: (choice) =>
              setState(() => _todayOnly = choice.first),
        ),
        Expanded(
          child: tasks.when(
            data: (items) => items.isEmpty
                ? Center(
                    child: Text(
                      _todayOnly ? 'Nothing for today' : 'No tasks yet',
                    ),
                  )
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) => _tile(items[i]),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Could not load tasks: $e')),
          ),
        ),
      ],
    );
  }
}
