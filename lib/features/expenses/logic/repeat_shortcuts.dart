import 'package:planner/contracts/expense_contract.dart';

/// Computes the top repeat-entry `(amountPaise, tagId)` shortcuts from
/// [expenses].
///
/// This is pure data logic only: the future quick-entry UI will take this list
/// and render each pair as a one-tap button, while this function has no
/// knowledge of UI at all.
///
/// Soft-deleted expenses (`deleted == true`) are excluded entirely from both
/// frequency counts and recency. Remaining expenses are grouped by their
/// `(amountPaise, tagId)` pair and ranked primarily by most recent `updatedAt`
/// descending (so a recently used combination jumps toward the top even if
/// used only once), with occurrence count descending as a tiebreaker.
List<({int amountPaise, String? tagId})> getRepeatShortcuts(
  List<Expense> expenses, {
  int limit = 5,
}) {
  if (limit <= 0 || expenses.isEmpty) {
    return const [];
  }

  final statsByPair =
      <({int amountPaise, String? tagId}), ({DateTime latest, int count})>{};

  for (final expense in expenses) {
    if (expense.deleted) {
      continue;
    }

    final key = (amountPaise: expense.amountPaise, tagId: expense.tagId);
    final existing = statsByPair[key];
    if (existing == null) {
      statsByPair[key] = (latest: expense.updatedAt, count: 1);
    } else {
      final latest = expense.updatedAt.isAfter(existing.latest)
          ? expense.updatedAt
          : existing.latest;
      statsByPair[key] = (latest: latest, count: existing.count + 1);
    }
  }

  if (statsByPair.isEmpty) {
    return const [];
  }

  final ranked = statsByPair.entries.toList()
    ..sort((a, b) {
      final recencyCmp = b.value.latest.compareTo(a.value.latest);
      if (recencyCmp != 0) {
        return recencyCmp;
      }
      return b.value.count.compareTo(a.value.count);
    });

  return ranked.take(limit).map((entry) => entry.key).toList();
}
