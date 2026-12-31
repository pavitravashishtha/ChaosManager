import 'dart:convert';
import 'dart:io';

import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';

/// Raw SMS inbox entry before transaction parsing or filtering.
class RawSmsMessage {
  /// Creates a [RawSmsMessage].
  const RawSmsMessage({
    required this.sender,
    required this.body,
    required this.timestamp,
  });

  /// Originating sender address or DLT header (e.g. `VM-HDFCBK`).
  final String sender;

  /// Full SMS text body.
  final String body;

  /// Message timestamp (UTC).
  final DateTime timestamp;
}

/// Thrown when the user denies Android's runtime `READ_SMS` permission.
class SmsPermissionDeniedException implements Exception {
  /// Creates an [SmsPermissionDeniedException].
  const SmsPermissionDeniedException([
    this.message = 'READ_SMS permission was denied by the user.',
  ]);

  /// Human-readable reason for the failure.
  final String message;

  @override
  String toString() => 'SmsPermissionDeniedException: $message';
}

/// Abstraction for reading messages from the device SMS inbox.
abstract class SmsInboxReader {
  /// Reads inbox messages, optionally restricted to messages at or after [since].
  Future<List<RawSmsMessage>> readInbox({DateTime? since});
}

/// Deterministic in-memory [SmsInboxReader] backed by `sms_dataset.json`.
///
/// Reuses the shared local fixture dataset without duplicating message text in
/// source control, assigning synthetic senders and sequential UTC timestamps.
class FakeSmsInboxReader implements SmsInboxReader {
  /// Creates a [FakeSmsInboxReader] reading raw bodies from [datasetPath].
  FakeSmsInboxReader({
    this.datasetPath = 'sms_dataset.json',
    DateTime? baseTimestamp,
  }) : baseTimestamp = baseTimestamp ?? DateTime.utc(2025, 11, 1, 9, 0);

  /// Path to the JSON array of sample SMS bodies.
  final String datasetPath;

  /// Starting UTC timestamp assigned to the first fixture message; each
  /// subsequent message advances by 1 hour.
  final DateTime baseTimestamp;

  static const List<String> _syntheticSenders = [
    'VM-HDFCBK',
    'AD-SBIUPI',
    'JD-ICICIB',
    'AX-EASEBZ',
    'BP-FAMPAY',
    'VM-AIRTEL',
    'AD-IRCTCI',
  ];

  List<RawSmsMessage>? _cachedMessages;

  List<RawSmsMessage> _loadMessages() {
    if (_cachedMessages != null) {
      return _cachedMessages!;
    }

    final file = File(datasetPath);
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! List) {
      throw FormatException(
        'Expected a JSON array of SMS strings in $datasetPath.',
      );
    }

    final messages = <RawSmsMessage>[];
    for (var i = 0; i < decoded.length; i++) {
      final entry = decoded[i];
      if (entry is! String) {
        throw FormatException(
          'Expected string SMS body at index $i in $datasetPath.',
        );
      }
      messages.add(
        RawSmsMessage(
          sender: _syntheticSenders[i % _syntheticSenders.length],
          body: entry,
          timestamp: baseTimestamp.add(Duration(hours: i)),
        ),
      );
    }

    _cachedMessages = List<RawSmsMessage>.unmodifiable(messages);
    return _cachedMessages!;
  }

  @override
  Future<List<RawSmsMessage>> readInbox({DateTime? since}) {
    final messages = _loadMessages();
    if (since == null) {
      return Future.value(messages);
    }
    final sinceUtc = since.toUtc();
    return Future.value(
      messages
          .where((message) => !message.timestamp.isBefore(sinceUtc))
          .toList(growable: false),
    );
  }
}

/// Real Android SMS inbox reader powered by `flutter_sms_inbox` and
/// `permission_handler`.
///
/// Requests `Permission.sms` (`READ_SMS`) at runtime on Android 6+ before
/// querying the SMS inbox, then applies any [since] filter in Dart.
class AndroidSmsInboxReader implements SmsInboxReader {
  /// Creates an [AndroidSmsInboxReader].
  AndroidSmsInboxReader({SmsQuery? query}) : _query = query ?? SmsQuery();

  final SmsQuery _query;

  /// Requests Android runtime `READ_SMS` permission declared in the manifest.
  ///
  /// Throws [SmsPermissionDeniedException] if the permission is not granted.
  Future<void> _ensurePermission() async {
    final status = await Permission.sms.request();
    if (!status.isGranted) {
      throw const SmsPermissionDeniedException();
    }
  }

  @override
  Future<List<RawSmsMessage>> readInbox({DateTime? since}) async {
    await _ensurePermission();

    final smsMessages = await _query.querySms(
      kinds: const [SmsQueryKind.inbox],
    );

    final sinceUtc = since?.toUtc();
    final results = <RawSmsMessage>[];
    for (final message in smsMessages) {
      final timestamp =
          message.date?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      if (sinceUtc != null && timestamp.isBefore(sinceUtc)) {
        continue;
      }
      results.add(
        RawSmsMessage(
          sender: message.sender ?? '',
          body: message.body ?? '',
          timestamp: timestamp,
        ),
      );
    }
    return results;
  }
}
