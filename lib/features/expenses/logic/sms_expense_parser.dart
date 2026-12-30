import 'amount_parser.dart';

/// Draft expense/credit parsed from a bank or UPI SMS message.
///
/// Used only as an unconfirmed suggestion for the user to approve, edit, or
/// skip in a review queue—never auto-saved without user confirmation.
class ParsedSmsExpense {
  /// Creates a [ParsedSmsExpense].
  const ParsedSmsExpense({
    required this.amountPaise,
    required this.merchant,
    required this.isDebit,
    required this.rawText,
  });

  /// Extracted transaction amount in whole paise (integer).
  final int amountPaise;

  /// Best-effort merchant/payee name, or `null` when no clear pattern matched.
  final String? merchant;

  /// `true` for money spent/debited, `false` for money credited/received.
  final bool isDebit;

  /// Original unmodified SMS text, kept for display on the review screen.
  final String rawText;
}

final RegExp _otpKeywordPattern = RegExp(
  r'\b(?:otp|one[\s-]time\s+password)\b',
  caseSensitive: false,
);
final RegExp _otpCodePattern = RegExp(r'\b\d{4,6}\b');
final RegExp _otpContextPattern = RegExp(
  r'\b(?:verification|verify|do\s+not\s+share|passcode|security\s+code)\b',
  caseSensitive: false,
);

final RegExp _promoPattern = RegExp(
  r'\b(?:sale|offer|offers|discount|coupon|promo|deal|deals)\b'
  r'|cashback\s+up\s*to'
  r'|\d+\s*%\s*off\b',
  caseSensitive: false,
);

final RegExp _selfTransferKeywordPattern = RegExp(
  r'\b(?:self|own\s+a/c|own\s+account)\b',
  caseSensitive: false,
);
final RegExp _accountRefPattern = RegExp(
  r'\b(?:a/c|acct|account)\b',
  caseSensitive: false,
);
final RegExp _atmPattern = RegExp(
  r'\batm\b|\bcash\s+withdrawal\b',
  caseSensitive: false,
);
final RegExp _cardBillPaymentPattern = RegExp(
  r'(?:credit\s+card|card)\s+(?:bill\s+)?payment'
  r'|bill\s+payment\s+of\b'
  r'|(?:credit\s+card|card).*?\bpayment\b.*?\breceived\b',
  caseSensitive: false,
);

final RegExp _rupeeAmountPattern = RegExp(
  r'(?:rs\.?|inr|₹)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
  caseSensitive: false,
);

final RegExp _debitKeywordPattern = RegExp(
  r'\b(?:debited|spent|paid|sent|withdrawn|purchase|purchased)\b',
  caseSensitive: false,
);
final RegExp _creditKeywordPattern = RegExp(
  r'\b(?:credited|received|deposited|refunded|refund)\b',
  caseSensitive: false,
);

final RegExp _upiSubTypeMerchantPattern = RegExp(
  r'\bUPI/(?:P2M|P2A|DR|CR)/([A-Za-z0-9][A-Za-z0-9 &._-]{1,40}?)(?=/|\s|$|[.,;])',
  caseSensitive: false,
);
final RegExp _upiSimpleMerchantPattern = RegExp(
  r'\bUPI/([A-Za-z0-9][A-Za-z0-9 &._-]{1,40}?)(?=/|\s|$|[.,;])',
  caseSensitive: false,
);
final RegExp _prepositionMerchantPattern = RegExp(
  r'(?:^|\s)(?:at|to|from)\s+([A-Za-z0-9][A-Za-z0-9 &._\x27-]{1,40}?)'
  r'(?=\s+(?:on|using|via|for|by|ref|txn|upi|avl|if|not)\b|[.,;\n\r]|$)',
  caseSensitive: false,
);

final RegExp _nonMerchantPrefixPattern = RegExp(
  r'^(?:a/c|acct|account|your|my|xx+\d*|bank|upi|p2m|p2a|txn)\b',
  caseSensitive: false,
);
final RegExp _hasLetterPattern = RegExp(r'[A-Za-z]');

bool _isOtpMessage(String text) {
  if (_otpKeywordPattern.hasMatch(text)) {
    return true;
  }
  return _otpCodePattern.hasMatch(text) && _otpContextPattern.hasMatch(text);
}

bool _isNonSpendMovement(String text) {
  if (_atmPattern.hasMatch(text)) {
    return true;
  }
  if (_cardBillPaymentPattern.hasMatch(text)) {
    return true;
  }
  if (_selfTransferKeywordPattern.hasMatch(text)) {
    return true;
  }
  // Transfer between two bank accounts mentioned in the same SMS.
  if (_accountRefPattern.allMatches(text).length >= 2) {
    return true;
  }
  return false;
}

bool _determineIsDebit(String text) {
  final debitMatch = _debitKeywordPattern.firstMatch(text);
  final creditMatch = _creditKeywordPattern.firstMatch(text);

  if (debitMatch != null && creditMatch == null) {
    return true;
  }
  if (creditMatch != null && debitMatch == null) {
    return false;
  }
  if (debitMatch != null && creditMatch != null) {
    return debitMatch.start <= creditMatch.start;
  }
  // Safer default when amount is present without explicit debit/credit wording.
  return true;
}

String? _cleanMerchantCandidate(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  if (!_hasLetterPattern.hasMatch(trimmed)) {
    return null;
  }
  if (_nonMerchantPrefixPattern.hasMatch(trimmed)) {
    return null;
  }
  return trimmed;
}

String? _extractMerchant(String text) {
  final upiTyped = _upiSubTypeMerchantPattern.firstMatch(text);
  if (upiTyped != null) {
    final cleaned = _cleanMerchantCandidate(upiTyped.group(1)!);
    if (cleaned != null) {
      return cleaned;
    }
  }

  final upiSimple = _upiSimpleMerchantPattern.firstMatch(text);
  if (upiSimple != null) {
    final cleaned = _cleanMerchantCandidate(upiSimple.group(1)!);
    if (cleaned != null) {
      return cleaned;
    }
  }

  for (final match in _prepositionMerchantPattern.allMatches(text)) {
    final cleaned = _cleanMerchantCandidate(match.group(1)!);
    if (cleaned != null) {
      return cleaned;
    }
  }

  return null;
}

/// Parses a raw bank or UPI [smsBody] into an unconfirmed [ParsedSmsExpense]
/// draft, or returns `null` if the text does not look like a spend/credit
/// transaction.
///
/// **Intentionally conservative:** This parser feeds a user review queue where
/// the user approves, edits, or skips suggested expenses—it never auto-creates
/// expenses silently. False negatives (skipping a real transaction) are safer
/// than false positives (inventing an expense from an OTP, promo, self-transfer,
/// ATM withdrawal, or card bill payment), so ambiguous messages return `null`.
ParsedSmsExpense? parseSmsExpense(String smsBody) {
  if (smsBody.trim().isEmpty) {
    return null;
  }
  if (_isOtpMessage(smsBody)) {
    return null;
  }
  if (_promoPattern.hasMatch(smsBody)) {
    return null;
  }
  if (_isNonSpendMovement(smsBody)) {
    return null;
  }

  final amountMatch = _rupeeAmountPattern.firstMatch(smsBody);
  if (amountMatch == null) {
    return null;
  }

  final numericText = amountMatch.group(1)!.replaceAll(',', '');
  final parsedAmount = parseRupeesToPaise(numericText);
  if (parsedAmount.paise == null) {
    return null;
  }

  return ParsedSmsExpense(
    amountPaise: parsedAmount.paise!,
    merchant: _extractMerchant(smsBody),
    isDebit: _determineIsDebit(smsBody),
    rawText: smsBody,
  );
}
