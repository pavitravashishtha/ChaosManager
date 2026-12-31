import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../contracts/task_contract.dart';
import 'drift_tags.dart';
import 'tasks_providers.dart';

/// Tick the tags that belong to a task. Each tick is saved straight away.
class TaskTagsDialog extends ConsumerWidget {
  const TaskTagsDialog(this.task, {super.key});

  final TaskItem task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = asTree(ref.watch(allTagsProvider).value ?? []);
    final chosen = ref.watch(taskTagLinksProvider).value?[task.id] ?? {};

    return AlertDialog(
      title: Text('Tags for ${task.title}',
          maxLines: 2, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: 360,
        height: 360,
        child: rows.isEmpty
            ? const Center(child: Text('No tags yet. Add some on the Tags page.'))
            : ListView.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  final (:tag, :depth) = rows[i];
                  return CheckboxListTile(
                    contentPadding: EdgeInsets.only(left: depth * 24.0),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(tag.name),
                    value: chosen.contains(tag.id),
                    onChanged: (on) => ref
                        .read(driftTagsProvider)
                        .setTag(task.id, tag.id, on ?? false),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
