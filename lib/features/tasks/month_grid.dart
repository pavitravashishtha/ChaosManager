import 'package:flutter/material.dart';

import 'calendar.dart';

/// A month calendar showing how many tasks each day has.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.selected,
    required this.today,
    required this.counts,
    required this.onSelect,
  });

  final DateTime selected;
  final DateTime today;
  final Map<DateTime, int> counts;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final cells = monthCells(selected);

    return Column(
      children: [
        Row(
          children: [
            for (final name in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
              Expanded(child: Center(child: Text(name))),
          ],
        ),
        for (var week = 0; week < cells.length; week += 7)
          Row(
            children: [
              for (final day in cells.sublist(week, week + 7))
                Expanded(
                  child: day == null
                      ? const SizedBox(height: 60)
                      : _cell(context, day),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime day) {
    final colors = Theme.of(context).colorScheme;
    final count = counts[day] ?? 0;

    return InkWell(
      onTap: () => onSelect(day),
      child: Container(
        height: 56,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: day == selected ? colors.primaryContainer : null,
          border: day == today ? Border.all(color: colors.primary) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        // Shrinks the text if it is too big for the box, e.g. large fonts.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${day.day}'),
              if (count > 0)
                Text('• $count', style: TextStyle(color: colors.primary)),
            ],
          ),
        ),
      ),
    );
  }
}
