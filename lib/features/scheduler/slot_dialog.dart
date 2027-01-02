import 'package:flutter/material.dart';

const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// 900 becomes "15:00".
String clock(int minute) => '${(minute ~/ 60).toString().padLeft(2, '0')}:'
    '${(minute % 60).toString().padLeft(2, '0')}';

typedef SlotInput = ({
  String title,
  int start,
  int end,
  Set<int> days,
});

/// Asks for a fixed slot.
class SlotDialog extends StatefulWidget {
  const SlotDialog({super.key});

  @override
  State<SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends State<SlotDialog> {
  final _title = TextEditingController();
  final _days = {1, 2, 3, 4, 5, 6, 7};
  int _start = 9 * 60;
  int _end = 10 * 60;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick(int current, ValueChanged<int> onPicked) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (!mounted || time == null) return;

    setState(() => onPicked(time.hour * 60 + time.minute));
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty || _days.isEmpty || _start == _end) {
      setState(() => _error = 'Enter a name, a valid time and at least a day.');
      return;
    }

    final SlotInput input = (
      title: title,
      start: _start,
      end: _end,
      days: _days,
    );
    Navigator.pop(context, input);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;

    return AlertDialog(
      title: const Text('Fixed slot'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _title,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextButton(
                onPressed: () => _pick(_start, (v) => _start = v),
                child: Text('Starts: ${clock(_start)}'),
              ),
              TextButton(
                onPressed: () => _pick(_end, (v) => _end = v),
                child: Text('Ends: ${clock(_end)}'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var day = 1; day <= 7; day++)
                    FilterChip(
                      label: Text(dayNames[day - 1]),
                      selected: _days.contains(day),
                      onSelected: (on) => setState(
                        () => on ? _days.add(day) : _days.remove(day),
                      ),
                    ),
                ],
              ),
              if (error != null)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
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
