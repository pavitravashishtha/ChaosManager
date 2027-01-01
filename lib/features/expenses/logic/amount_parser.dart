/// Result of parsing a rupee amount string into integer paise.
typedef AmountParseResult = ({int? paise, String? error});

final RegExp _numericPattern = RegExp(r'^\d+(?:\.\d+)?$|^\.\d+$');

/// Maximum rupees before multiplying by 100 risks 64-bit signed int overflow.
const int _maxWholeRupees = 90000000000000000;

/// Parses a rupee amount string (such as `"49.50"` or `"120"`) into whole
/// integer paise without using `double`.
///
/// Accepts up to 2 decimal places. Rejects empty, zero, negative, and invalid
/// input with a user-facing error message.
AmountParseResult parseRupeesToPaise(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return (paise: null, error: 'Please enter an amount.');
  }
  if (trimmed.startsWith('-')) {
    return (paise: null, error: 'Amount must be greater than zero.');
  }
  if (!_numericPattern.hasMatch(trimmed)) {
    return (
      paise: null,
      error: 'Enter a valid number (e.g. 120 or 49.50).',
    );
  }

  final parts = trimmed.split('.');
  final wholePart = parts[0].isEmpty ? '0' : parts[0];
  final fracPart = parts.length == 2 ? parts[1] : '';

  if (fracPart.length > 2) {
    return (paise: null, error: 'Enter at most 2 decimal places.');
  }

  final rupees = int.tryParse(wholePart);
  if (rupees == null || rupees > _maxWholeRupees) {
    return (paise: null, error: 'Amount is too large.');
  }

  final paisePart = int.parse(fracPart.padRight(2, '0'));
  final totalPaise = rupees * 100 + paisePart;

  if (totalPaise <= 0) {
    return (paise: null, error: 'Amount must be greater than zero.');
  }

  return (paise: totalPaise, error: null);
}

/// Formats an integer [amountPaise] value as rupees using integer arithmetic
/// only (no `double`).
String formatPaiseAsRupees(int amountPaise) {
  final sign = amountPaise < 0 ? '-' : '';
  final abs = amountPaise.abs();
  final rupees = abs ~/ 100;
  final paise = abs % 100;
  if (paise == 0) {
    return '$sign₹$rupees';
  }
  return '$sign₹$rupees.${paise.toString().padLeft(2, '0')}';
}
