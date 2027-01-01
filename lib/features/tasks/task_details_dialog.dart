import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'drift_tasks.dart';

typedef TaskDetails = ({DateTime? deadline, int? minutes, int priority});

/// Edits what the scheduler needs. Returns null if cancelled.
class TaskDetailsDialog extends StatefulWidget {
  const TaskDetailsDialog(this.task, {super.key});

  final TaskEntry task;

  @override
  State<TaskDetailsDialog> createState() => _TaskDetailsDialogState();
}

class _TaskDetailsDialogState extends State<TaskDetailsDialog> {
  late DateTime? _deadline = widget.task.deadline;
  late int _priority = widget.task.priority.clamp(1, 3);
  late final _minutes = TextEditingController(
    text: widget.task.estimateMinutes?.toString() ?? '',
  );

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (!mounted || date == null) return;

    setState(() => _deadline = date);
  }

  void _save() {
    final minutes = int.tryParse(_minutes.text);
    final TaskDetails details = (
      deadline: _deadline,
      minutes: minutes == null || minutes == 0 ? null : minutes,
      priority: _priority,
    );
    Navigator.pop(context, details);
  }

  @override
  Widget build(BuildContext context) {
    final deadline = _deadline;

    return AlertDialog(
      title: const Text('Task details'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text(
                    deadline == null
                        ? 'Set deadline'
                        : MaterialLocalizations.of(context)
                            .formatMediumDate(deadline),
                  ),
                  onPressed: _pickDeadline,
                ),
                if (deadline != null)
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Remove deadline',
                    onPressed: () => setState(() => _deadline = null),
                  ),
              ],
            ),
            TextField(
              controller: _minutes,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              decoration:
                  const InputDecoration(labelText: 'Estimated minutes'),
            ),
            const SizedBox(height: 16),
            const Text('Priority'),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 1, label: Text('Low')),
                ButtonSegment(value: 2, label: Text('Medium')),
                ButtonSegment(value: 3, label: Text('High')),
              ],
              selected: {_priority},
              onSelectionChanged: (choice) =>
                  setState(() => _priority = choice.first),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
