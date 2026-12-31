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

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;

    _title.clear();
    _focus.requestFocus(); // Ready for the next task.
    await ref.read(driftTasksProvider).add(title);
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

  Widget _tile(TaskItem task) {
    final chosen = ref.watch(taskTagLinksProvider).value?[task.id] ?? {};
    // Deleted tags are not in this list, so their names disappear.
    final names = [
      for (final tag in ref.watch(allTagsProvider).value ?? [])
        if (chosen.contains(tag.id)) tag.name,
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
      subtitle: names.isEmpty ? null : Text(names.join(', ')),
      onTap: () => _edit(task),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.label_outline),
            tooltip: 'Choose tags',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => TaskTagsDialog(task),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete task',
            onPressed: () => _delete(task),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(allTasksProvider);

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
        Expanded(
          child: tasks.when(
            data: (items) => items.isEmpty
                ? const Center(child: Text('No tasks yet'))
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
