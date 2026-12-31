import 'package:planner/contracts/expense_contract.dart';

/// Column headers for the stable CSV backup/restore format.
///
/// **Stability note:** This format is intended to remain backwards-compatible
/// across app versions for Coffr-style "export as CSV, import CSV" backup and
/// restore. Once users or sync tools depend on exported files, treat field
/// order, column names, and serialization conventions as a versioned contract—do
/// not reorder, rename, or repurpose columns casually.
const List<String> _expenseCsvHeader = [
  'id',
  'amountPaise',
  'tagId',
  'date',
  'note',
  'isFixedCost',
  'updatedAt',
  'deleted',
];

/// Column headers for the stable monthly-budget CSV backup/restore format.
///
/// See [_expenseCsvHeader] regarding format stability across app versions.
const List<String> _budgetCsvHeader = [
  'id',
  'month',
  'tagId',
  'limitPaise',
  'updatedAt',
  'deleted',
];

final RegExp _yearMonthPattern = RegExp(r'^(\d{4})-(\d{2})$');

String _escapeCsvField(String value) {
  final needsQuotes =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) {
    return value;
  }
  final doubledQuotes = value.replaceAll('"', '""');
  return '"$doubledQuotes"';
}

String _encodeCsvRow(List<String> fields) {
  return fields.map(_escapeCsvField).join(',');
}

List<List<String>> _parseCsvRows(String csv) {
  if (csv.isEmpty) {
    return const [];
  }

  final rows = <List<String>>[];
  var currentRow = <String>[];
  final currentField = StringBuffer();
  var inQuotes = false;
  var fieldStarted = false;
  var justClosedQuote = false;

  for (var i = 0; i < csv.length; i++) {
    final char = csv[i];

    if (inQuotes) {
      if (char == '"') {
        if (i + 1 < csv.length && csv[i + 1] == '"') {
          currentField.write('"');
          i++;
        } else {
          inQuotes = false;
          justClosedQuote = true;
        }
      } else {
        currentField.write(char);
      }
      continue;
    }

    if (justClosedQuote) {
      if (char == ',') {
        currentRow.add(currentField.toString());
        currentField.clear();
        fieldStarted = false;
        justClosedQuote = false;
        continue;
      }
      if (char == '\r' || char == '\n') {
        if (char == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') {
          i++;
        }
        currentRow.add(currentField.toString());
        currentField.clear();
        rows.add(currentRow);
        currentRow = <String>[];
        fieldStarted = false;
        justClosedQuote = false;
        continue;
      }
      throw FormatException(
        'Row ${rows.length + 1}: unexpected character "$char" after closing quote.',
      );
    }

    if (char == '"') {
      if (fieldStarted) {
        throw FormatException(
          'Row ${rows.length + 1}: unescaped quote inside unquoted field.',
        );
      }
      inQuotes = true;
      fieldStarted = true;
    } else if (char == ',') {
      currentRow.add(currentField.toString());
      currentField.clear();
      fieldStarted = false;
    } else if (char == '\r' || char == '\n') {
      if (char == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') {
        i++;
      }
      currentRow.add(currentField.toString());
      currentField.clear();
      rows.add(currentRow);
      currentRow = <String>[];
      fieldStarted = false;
    } else {
      currentField.write(char);
      fieldStarted = true;
    }
  }

  if (inQuotes) {
    throw FormatException(
      'Row ${rows.length + 1}: unterminated quoted field.',
    );
  }

  if (fieldStarted || currentRow.isNotEmpty) {
    currentRow.add(currentField.toString());
    rows.add(currentRow);
  }

  // Tolerate trailing blank lines at the end of the file.
  while (rows.isNotEmpty &&
      rows.last.length == 1 &&
      rows.last.first.isEmpty) {
    rows.removeLast();
  }

  return rows;
}

void _validateHeader(List<String> actual, List<String> expected) {
  if (actual.length != expected.length) {
    throw FormatException(
      'Row 1: expected ${expected.length} header columns (${expected.join(',')}), found ${actual.length}.',
    );
  }
  for (var i = 0; i < expected.length; i++) {
    if (actual[i] != expected[i]) {
      throw FormatException(
        'Row 1: expected header column "${expected[i]}" at index $i, found "${actual[i]}".',
      );
    }
  }
}

bool _parseBoolField(String raw, int rowNumber, String fieldName) {
  if (raw == 'true') {
    return true;
  }
  if (raw == 'false') {
    return false;
  }
  throw FormatException(
    'Row $rowNumber: invalid boolean "$raw" for $fieldName.',
  );
}

DateTime _parseUtcDateField(String raw, int rowNumber, String fieldName) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException(
      'Row $rowNumber: invalid ISO 8601 date "$raw" for $fieldName.',
    );
  }
  return parsed.toUtc();
}

String _monthToIsoFirstDay(String month) {
  final match = _yearMonthPattern.firstMatch(month);
  if (match == null) {
    throw FormatException('Invalid budget month "$month" (expected YYYY-MM).');
  }
  final year = int.parse(match.group(1)!);
  final monthNum = int.parse(match.group(2)!);
  if (monthNum < 1 || monthNum > 12) {
    throw FormatException('Invalid budget month "$month" (month must be 01-12).');
  }
  return DateTime.utc(year, monthNum, 1).toIso8601String();
}

String _isoToMonthString(String raw, int rowNumber) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException(
      'Row $rowNumber: invalid ISO date "$raw" for month.',
    );
  }
  final utc = parsed.toUtc();
  final y = utc.year.toString().padLeft(4, '0');
  final m = utc.month.toString().padLeft(2, '0');
  return '$y-$m';
}

/// Serializes [expenses] into a standard CSV backup string.
///
/// Includes soft-deleted expenses (`deleted == true`) so exports are complete
/// backups. Dates (`date` and `updatedAt`) are serialized as ISO 8601 UTC
/// strings.
///
/// **Format stability:** Column order and names
/// (`id,amountPaise,tagId,date,note,isFixedCost,updatedAt,deleted`) are meant
/// to stay stable across app versions for Coffr-style export/import backup and
/// restore; change them only with an explicit migration plan.
String expensesToCsv(List<Expense> expenses) {
  final lines = <String>[
    _encodeCsvRow(_expenseCsvHeader),
    for (final expense in expenses)
      _encodeCsvRow([
        expense.id,
        expense.amountPaise.toString(),
        expense.tagId ?? '',
        expense.date.toUtc().toIso8601String(),
        expense.note ?? '',
        expense.isFixedCost.toString(),
        expense.updatedAt.toUtc().toIso8601String(),
        expense.deleted.toString(),
      ]),
  ];
  return lines.join('\n');
}

/// Parses a CSV backup string produced by [expensesToCsv] back into a list of
/// [Expense] records.
///
/// Supports quoted fields containing commas, escaped double quotes (`""`), and
/// embedded newlines, and tolerates trailing blank lines.
///
/// Throws a [FormatException] naming the 1-based CSV row number if the header
/// is missing/invalid or if any data row has the wrong number of fields, an
/// unparseable `amountPaise`, or an unparseable date/boolean.
List<Expense> expensesFromCsv(String csv) {
  final rows = _parseCsvRows(csv);
  if (rows.isEmpty) {
    throw const FormatException('Row 1: missing CSV header row.');
  }
  _validateHeader(rows.first, _expenseCsvHeader);

  final expenses = <Expense>[];
  for (var i = 1; i < rows.length; i++) {
    final rowNumber = i + 1;
    final row = rows[i];
    if (row.length != _expenseCsvHeader.length) {
      throw FormatException(
        'Row $rowNumber: expected ${_expenseCsvHeader.length} fields, found ${row.length}.',
      );
    }

    final id = row[0];
    if (id.isEmpty) {
      throw FormatException('Row $rowNumber: id cannot be empty.');
    }

    final amountPaise = int.tryParse(row[1]);
    if (amountPaise == null) {
      throw FormatException(
        'Row $rowNumber: invalid amountPaise "${row[1]}".',
      );
    }

    final tagId = row[2].isEmpty ? null : row[2];
    final date = _parseUtcDateField(row[3], rowNumber, 'date');
    final note = row[4].isEmpty ? null : row[4];
    final isFixedCost = _parseBoolField(row[5], rowNumber, 'isFixedCost');
    final updatedAt = _parseUtcDateField(row[6], rowNumber, 'updatedAt');
    final deleted = _parseBoolField(row[7], rowNumber, 'deleted');

    expenses.add(
      Expense(
        id: id,
        amountPaise: amountPaise,
        tagId: tagId,
        date: date,
        note: note,
        isFixedCost: isFixedCost,
        updatedAt: updatedAt,
        deleted: deleted,
      ),
    );
  }
  return expenses;
}

/// Serializes [budgets] into a standard CSV backup string.
///
/// Includes soft-deleted budgets (`deleted == true`) for full backup/restore.
/// `month` (`YYYY-MM`) is serialized as an ISO 8601 UTC date string for the
/// first day of that month, and `updatedAt` as an ISO 8601 UTC timestamp.
///
/// **Format stability:** Column order and names
/// (`id,month,tagId,limitPaise,updatedAt,deleted`) are meant to stay stable
/// across app versions for Coffr-style export/import backup and restore.
String budgetsToCsv(List<Budget> budgets) {
  final lines = <String>[
    _encodeCsvRow(_budgetCsvHeader),
    for (final budget in budgets)
      _encodeCsvRow([
        budget.id,
        _monthToIsoFirstDay(budget.month),
        budget.tagId ?? '',
        budget.limitPaise.toString(),
        budget.updatedAt.toUtc().toIso8601String(),
        budget.deleted.toString(),
      ]),
  ];
  return lines.join('\n');
}

/// Parses a CSV backup string produced by [budgetsToCsv] back into a list of
/// [Budget] records.
///
/// Throws a [FormatException] naming the 1-based CSV row number if the header
/// is missing/invalid or if any data row has the wrong number of fields, an
/// unparseable `limitPaise`, or an unparseable `month`/`updatedAt`.
List<Budget> budgetsFromCsv(String csv) {
  final rows = _parseCsvRows(csv);
  if (rows.isEmpty) {
    throw const FormatException('Row 1: missing CSV header row.');
  }
  _validateHeader(rows.first, _budgetCsvHeader);

  final budgets = <Budget>[];
  for (var i = 1; i < rows.length; i++) {
    final rowNumber = i + 1;
    final row = rows[i];
    if (row.length != _budgetCsvHeader.length) {
      throw FormatException(
        'Row $rowNumber: expected ${_budgetCsvHeader.length} fields, found ${row.length}.',
      );
    }

    final id = row[0];
    if (id.isEmpty) {
      throw FormatException('Row $rowNumber: id cannot be empty.');
    }

    final month = _isoToMonthString(row[1], rowNumber);
    final tagId = row[2].isEmpty ? null : row[2];

    final limitPaise = int.tryParse(row[3]);
    if (limitPaise == null) {
      throw FormatException(
        'Row $rowNumber: invalid limitPaise "${row[3]}".',
      );
    }

    final updatedAt = _parseUtcDateField(row[4], rowNumber, 'updatedAt');
    final deleted = _parseBoolField(row[5], rowNumber, 'deleted');

    budgets.add(
      Budget(
        id: id,
        month: month,
        tagId: tagId,
        limitPaise: limitPaise,
        updatedAt: updatedAt,
        deleted: deleted,
      ),
    );
  }
  return budgets;
}
