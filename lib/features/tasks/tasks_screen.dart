import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tasks_providers.dart';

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

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(allTasksProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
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
        Expanded(
          child: tasks.when(
            data: (items) => items.isEmpty
                ? const Center(child: Text('No tasks yet'))
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) =>
                        ListTile(title: Text(items[i].title)),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Could not load tasks: $e')),
          ),
        ),
      ],
    );
  }
}
