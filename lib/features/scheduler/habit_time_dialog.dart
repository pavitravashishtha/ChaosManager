import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'slot_dialog.dart';

typedef HabitTime = ({int start, int minutes});

/// Asks when a habit should happen and for how long.
class HabitTimeDialog extends StatefulWidget {
  const HabitTimeDialog({
    super.key,
    required this.name,
    this.start,
    this.minutes,
  });

  final String name;
  final int? start;
  final int? minutes;

  @override
  State<HabitTimeDialog> createState() => _HabitTimeDialogState();
}

class _HabitTimeDialogState extends State<HabitTimeDialog> {
  late int _start = widget.start ?? 17 * 60;
  late final _minutes =
      TextEditingController(text: '${widget.minutes ?? 30}');

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _start ~/ 60, minute: _start % 60),
    );
    if (!mounted || time == null) return;

    setState(() => _start = time.hour * 60 + time.minute);
  }

  void _save() {
    final minutes = int.tryParse(_minutes.text) ?? 0;
    if (minutes == 0) return;

    final HabitTime result = (start: _start, minutes: minutes);
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: _pick,
            child: Text('Preferred time: ${clock(_start)}'),
          ),
          TextField(
            controller: _minutes,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: const InputDecoration(labelText: 'Minutes'),
          ),
        ],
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
