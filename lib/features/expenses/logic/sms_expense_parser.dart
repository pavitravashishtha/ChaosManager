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
    this.paymentMethod,
    required this.rawText,
  });

  /// Extracted transaction amount in whole paise (integer).
  final int amountPaise;

  /// Best-effort merchant/payee name, or `null` when no clear pattern matched.
  final String? merchant;

  /// `true` for money spent/debited, `false` for money credited/received.
  final bool isDebit;

  /// Best-effort payment method (`'UPI'` for UPI-style messages, else `null`).
  final String? paymentMethod;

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

// Specific promotional phrases (avoid matching generic footer words like
// "best offers & more" on legitimate recharge receipts).
final RegExp _promoPattern = RegExp(
  r'\d+\s*%\s*off\b'
  r'|cashback\s+up\s*to\b'
  r'|\bflat\s+\d+\s*%'
  r'|\boffer\s+valid\b'
  r'|\b(?:promo|coupon)\s*code\b'
  r'|\bdiscount\s+(?:code|up\s*to)\b',
  caseSensitive: false,
);
final RegExp _completedTxnVerbPattern = RegExp(
  r'\b(?:recharged|debited|paid|spent|deducted|charged)\b',
  caseSensitive: false,
);

// Refund notices represent reversals, not new expenses to auto-log.
final RegExp _refundPattern = RegExp(r'\brefund', caseSensitive: false);

// Failed or conditional messages where no confirmed transaction occurred.
final RegExp _failedOrConditionalPattern = RegExp(
  r'\bcould\s+not\s+be\s+completed\b'
  r'|\bwas\s+not\s+completed\b'
  r'|\bhas\s+failed\b'
  r'|\bretry\s+the\s+payment\b'
  r'|\bif\s+debited\b',
  caseSensitive: false,
);

// Pending/unapproved payment requests or future-tense debit notices.
final RegExp _pendingRequestPattern = RegExp(
  r'\byou\s+have\s+been\s+requested\s+to\s+pay\b'
  r'|\bhas\s+requested\s+money\s+from\s+you\b'
  r'|\bwill\s+be\s+debited\b',
  caseSensitive: false,
);

// UPI mandate cancellations are administrative, not a completed charge.
final RegExp _mandateKeywordPattern = RegExp(
  r'\bmandate\b',
  caseSensitive: false,
);
final RegExp _cancelledKeywordPattern = RegExp(
  r'\bcancelled?\b',
  caseSensitive: false,
);

// Loan disbursements are loan proceeds/movements, not everyday spending.
final RegExp _loanKeywordPattern = RegExp(r'\bloan\b', caseSensitive: false);
final RegExp _disbursedKeywordPattern = RegExp(
  r'\bdisbursed\b',
  caseSensitive: false,
);

// Insurance certificate notices and IRCTC ticket-refund-via-agent notices.
final RegExp _insuranceNoticePattern = RegExp(
  r'\binsurance\s+certificate|\bpremium\s+rs\b',
  caseSensitive: false,
);
final RegExp _tktCancelledPattern = RegExp(
  r'\btkt\s+cancelled\b',
  caseSensitive: false,
);
final RegExp _collectWordPattern = RegExp(
  r'\bcollect\b',
  caseSensitive: false,
);
final RegExp _agentWordPattern = RegExp(r'\bagent\b', caseSensitive: false);

final RegExp _selfTransferKeywordPattern = RegExp(
  r'\b(?:self|own\s+a/c|own\s+account)\b',
  caseSensitive: false,
);
final RegExp _accountRefPattern = RegExp(
  r'(?<!<)\b(?:a/c|acct|account)\b(?!>)',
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
// Fallback for bank SMS formats like "A/C <ACCOUNT> debited by 1000.00" that
// omit the currency prefix.
final RegExp _verbAmountFallbackPattern = RegExp(
  r'\b(?:debited|credited)\s+by\s+([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
  caseSensitive: false,
);

final RegExp _debitKeywordPattern = RegExp(
  r'\b(?:debited|spent|paid|sent|withdrawn|purchase|purchased|deducted|charged|recharged)\b',
  caseSensitive: false,
);
final RegExp _creditKeywordPattern = RegExp(
  r'\b(?:credited|received|deposited|credit)\b',
  caseSensitive: false,
);

final RegExp _upiSubTypeMerchantPattern = RegExp(
  r'\bUPI/(?:P2M|P2A|DR|CR)/([A-Za-z0-9<][A-Za-z0-9 <>&._-]{1,40}?)(?=/|\s|$|[.,;])',
  caseSensitive: false,
);
final RegExp _upiSimpleMerchantPattern = RegExp(
  r'\bUPI/([A-Za-z0-9<][A-Za-z0-9 <>&._-]{1,40}?)(?=/|\s|$|[.,;])',
  caseSensitive: false,
);
final RegExp _trfToMerchantPattern = RegExp(
  r'\btrf\s+to\s+([A-Za-z0-9<][A-Za-z0-9 <>&._\x27-]{1,40}?)'
  r'(?=\s+(?:refno|ref|on|using|via|vide|for|by|with|txn|upi|avl|if|not)\b|[.,;\n\r]|$)',
  caseSensitive: false,
);
final RegExp _prepositionMerchantPattern = RegExp(
  r'(?:^|\s)(?:at|to|from)\s+([A-Za-z0-9<][A-Za-z0-9 <>&._\x27-]{1,40}?)'
  r'(?=\s+(?:refno|ref|on|using|via|vide|for|by|with|txn|upi|avl|if|not)\b|[.,;\n\r]|$)',
  caseSensitive: false,
);

final RegExp _nonMerchantPrefixPattern = RegExp(
  r'^(?:a/c|acct|account|your|my|xx+\d*|bank|upi|p2m|p2a|txn|refno|ref'
  r'|know|check|view|click|learn|read|share|update|pay|login|more|details'
  r'|venue)\b'
  r'|^<(?:ref_id|txn_id|account|order_id|url|phone|date|time|balance|pnr|amount)>',
  caseSensitive: false,
);
final RegExp _hasLetterPattern = RegExp(r'[A-Za-z]');

bool _isOtpMessage(String text) {
  if (_otpKeywordPattern.hasMatch(text)) {
    return true;
  }
  return _otpCodePattern.hasMatch(text) && _otpContextPattern.hasMatch(text);
}

// Known gap: generic service-invoice messages with no currency symbol before
// the amount (e.g. "Services of 315.00 ... From MERCHANT") are not yet handled,
// intentionally left out to avoid overfitting to that single sample.
bool _isPromotionalMessage(String text) {
  final promoMatch = _promoPattern.firstMatch(text);
  if (promoMatch == null) {
    return false;
  }
  // If a completed transaction verb precedes the promo phrase (e.g.
  // "Rs 249 recharged! ... Offer valid ..."), keep it as a real transaction.
  final verbMatch = _completedTxnVerbPattern.firstMatch(text);
  if (verbMatch != null && verbMatch.start < promoMatch.start) {
    return false;
  }
  return true;
}

bool _isExcludedNonTransaction(String text) {
  if (_refundPattern.hasMatch(text)) {
    return true;
  }
  if (_failedOrConditionalPattern.hasMatch(text)) {
    return true;
  }
  if (_pendingRequestPattern.hasMatch(text)) {
    return true;
  }
  if (_mandateKeywordPattern.hasMatch(text) &&
      _cancelledKeywordPattern.hasMatch(text)) {
    return true;
  }
  if (_loanKeywordPattern.hasMatch(text) &&
      _disbursedKeywordPattern.hasMatch(text)) {
    return true;
  }
  if (_insuranceNoticePattern.hasMatch(text)) {
    return true;
  }
  if (_tktCancelledPattern.hasMatch(text) &&
      _collectWordPattern.hasMatch(text) &&
      _agentWordPattern.hasMatch(text)) {
    return true;
  }
  return false;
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

  final trfMatch = _trfToMerchantPattern.firstMatch(text);
  if (trfMatch != null) {
    final cleaned = _cleanMerchantCandidate(trfMatch.group(1)!);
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

final RegExp _upiPaymentPattern = RegExp(
  r'\bupi\b|upi/',
  caseSensitive: false,
);

String? _extractPaymentMethod(String text) {
  return _upiPaymentPattern.hasMatch(text) ? 'UPI' : null;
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
  if (_isExcludedNonTransaction(smsBody)) {
    return null;
  }
  if (_isPromotionalMessage(smsBody)) {
    return null;
  }
  if (_isNonSpendMovement(smsBody)) {
    return null;
  }

  final amountMatch =
      _rupeeAmountPattern.firstMatch(smsBody) ??
      _verbAmountFallbackPattern.firstMatch(smsBody);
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
    paymentMethod: _extractPaymentMethod(smsBody),
    rawText: smsBody,
  );
}
