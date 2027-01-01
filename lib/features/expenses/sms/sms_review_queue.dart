import 'dart:convert';

import 'package:planner/contracts/expense_contract.dart';
import 'package:uuid/uuid.dart';

import '../logic/sms_expense_parser.dart';
import 'sms_inbox_reader.dart';

const Uuid _uuid = Uuid();

/// Decision state for a parsed transaction SMS in the review queue.
enum ReviewDecision {
  /// Waiting for the user to approve, edit, or skip.
  pending,

  /// Approved by the user and saved as a real [Expense].
  approved,

  /// Dismissed by the user so re-scanning the inbox ignores it.
  skipped,
}

/// Stable identity for an SMS message so re-scanning the inbox never
/// re-surfaces a message the user has already approved or skipped.
class SmsReviewKey {
  /// Creates an [SmsReviewKey].
  const SmsReviewKey({
    required this.sender,
    required this.timestamp,
    required this.bodyHash,
  });

  /// Originating sender address or DLT header.
  final String sender;

  /// Original message timestamp.
  final DateTime timestamp;

  /// Stable hash digest of the raw SMS body.
  final String bodyHash;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SmsReviewKey &&
            other.sender == sender &&
            other.timestamp == timestamp &&
            other.bodyHash == bodyHash;
  }

  @override
  int get hashCode => Object.hash(sender, timestamp, bodyHash);
}

/// A parsed debit SMS waiting in or tracked by the review queue.
class SmsReviewItem {
  /// Creates an [SmsReviewItem].
  const SmsReviewItem({
    required this.key,
    required this.parsed,
    required this.decision,
    this.decidedAt,
  });

  /// Stable message identity.
  final SmsReviewKey key;

  /// Parsed transaction details from [parseSmsExpense].
  final ParsedSmsExpense parsed;

  /// Current review state.
  final ReviewDecision decision;

  /// Timestamp when the user decided on this item, if already reviewed.
  final DateTime? decidedAt;
}

/// Persistence contract for remembering which SMS messages have already been
/// approved or skipped.
abstract class ReviewedSmsContract {
  /// Returns the recorded decision for [key], or `null` if never seen.
  Future<ReviewDecision?> getDecision(SmsReviewKey key);

  /// Records the user's [decision] for [key].
  Future<void> recordDecision(SmsReviewKey key, ReviewDecision decision);

  /// Returns all keys that have a recorded non-pending decision.
  Future<List<SmsReviewKey>> getAllDecidedKeys();
}

/// In-memory [ReviewedSmsContract] for local development and testing.
///
/// Mirrors the fake repository pattern used across the feature so review-queue
/// logic can be swapped onto persistent storage later without changing callers.
class FakeReviewedSmsContract implements ReviewedSmsContract {
  /// Creates a [FakeReviewedSmsContract], optionally seeded with
  /// [initialDecisions].
  FakeReviewedSmsContract({
    Map<SmsReviewKey, ReviewDecision> initialDecisions = const {},
  }) : _decisions = Map<SmsReviewKey, ReviewDecision>.from(initialDecisions);

  final Map<SmsReviewKey, ReviewDecision> _decisions;

  @override
  Future<ReviewDecision?> getDecision(SmsReviewKey key) {
    return Future.value(_decisions[key]);
  }

  @override
  Future<void> recordDecision(SmsReviewKey key, ReviewDecision decision) {
    _decisions[key] = decision;
    return Future.value();
  }

  @override
  Future<List<SmsReviewKey>> getAllDecidedKeys() {
    return Future.value(
      _decisions.entries
          .where((entry) => entry.value != ReviewDecision.pending)
          .map((entry) => entry.key)
          .toList(growable: false),
    );
  }
}

/// Computes a deterministic dual-32-bit FNV-1a digest of UTF-8 bytes so keys
/// stay identical across app restarts without extra dependencies.
String _hashBody(String body) {
  final bytes = utf8.encode(body);
  var h1 = 0x811c9dc5;
  var h2 = 0x9e3779b1;
  for (final b in bytes) {
    h1 = ((h1 ^ b) * 0x01000193) & 0xffffffff;
    h2 = ((h2 ^ (b + 31)) * 0x85ebca6b) & 0xffffffff;
  }
  final p1 = h1.toRadixString(16).padLeft(8, '0');
  final p2 = h2.toRadixString(16).padLeft(8, '0');
  return '$p1$p2';
}

/// Builds a stable [SmsReviewKey] for [message].
SmsReviewKey keyFor(RawSmsMessage message) {
  return SmsReviewKey(
    sender: message.sender,
    timestamp: message.timestamp,
    bodyHash: _hashBody(message.body),
  );
}

/// Builds the pending review queue from raw inbox [messages], sorted
/// newest-first by message timestamp.
///
/// Already-decided items (`approved` or `skipped`), non-transaction messages,
/// and credits (`isDebit == false`) are filtered out **before** the queue is
/// constructed rather than merely hidden in the UI. This app tracks spending
/// only (not income) and must never re-surface previously reviewed messages on
/// subsequent inbox scans, so filtering here prevents future UI changes from
/// accidentally rendering credits or stale messages with alternate styling.
Future<List<SmsReviewItem>> buildReviewQueue(
  List<RawSmsMessage> messages,
  ReviewedSmsContract reviewedContract,
) async {
  final items = <SmsReviewItem>[];

  for (final message in messages) {
    final key = keyFor(message);
    final existingDecision = await reviewedContract.getDecision(key);
    if (existingDecision == ReviewDecision.approved ||
        existingDecision == ReviewDecision.skipped) {
      continue;
    }

    final parsed = parseSmsExpense(message.body);
    if (parsed == null || !parsed.isDebit) {
      continue;
    }

    items.add(
      SmsReviewItem(
        key: key,
        parsed: parsed,
        decision: ReviewDecision.pending,
      ),
    );
  }

  items.sort((a, b) => b.key.timestamp.compareTo(a.key.timestamp));
  return items;
}

/// Converts a pending [SmsReviewItem] into an unsaved [Expense] ready for
/// `ExpenseContract.addExpense`.
///
/// Uses the SMS's own date (truncated to midnight, preserving UTC-ness) rather
/// than "today", defaults [tagId] to `null` so uncategorized imports stay easy
/// to spot, and intentionally performs no persistence side effects — callers
/// must save the expense first and only then call
/// [ReviewedSmsContract.recordDecision].
Expense draftExpenseFrom(
  SmsReviewItem item, {
  String? tagId,
  String? paymentMethod,
  bool isFixedCost = false,
}) {
  final ts = item.key.timestamp;
  final expenseDate = ts.isUtc
      ? DateTime.utc(ts.year, ts.month, ts.day)
      : DateTime(ts.year, ts.month, ts.day);

  final merchant = item.parsed.merchant?.trim();
  final rawText = item.parsed.rawText;
  final note = (merchant != null && merchant.isNotEmpty)
      ? merchant
      : (rawText.length <= 60 ? rawText : '${rawText.substring(0, 60)}...');

  return Expense(
    id: _uuid.v4(),
    amountPaise: item.parsed.amountPaise,
    tagId: tagId,
    date: expenseDate,
    note: note,
    paymentMethod: paymentMethod ?? item.parsed.paymentMethod,
    isFixedCost: isFixedCost,
    updatedAt: DateTime.now().toUtc(),
    deleted: false,
  );
}

