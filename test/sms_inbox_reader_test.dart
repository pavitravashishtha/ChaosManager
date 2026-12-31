import 'dart:convert';
import 'dart:io';

import 'package:chaos_manager/features/expenses/sms/sms_inbox_reader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'FakeSmsInboxReader returns all messages from sms_dataset.json with synthetic metadata',
    () async {
      final expectedRaw =
          jsonDecode(File('sms_dataset.json').readAsStringSync()) as List<dynamic>;
      final reader = FakeSmsInboxReader();

      final messages = await reader.readInbox();

      expect(messages.length, expectedRaw.length);
      expect(messages.first.body, expectedRaw.first);
      expect(messages.last.body, expectedRaw.last);
      for (final message in messages) {
        expect(message.sender, isNotEmpty);
        expect(message.timestamp.isUtc, isTrue);
      }
    },
  );

  test('FakeSmsInboxReader filters messages when since is provided', () async {
    final base = DateTime.utc(2025, 11, 1, 9, 0);
    final reader = FakeSmsInboxReader(baseTimestamp: base);

    final all = await reader.readInbox();
    final cutoff = base.add(const Duration(hours: 100));
    final recent = await reader.readInbox(since: cutoff);

    expect(recent.length, all.length - 100);
    expect(recent.first.timestamp, cutoff);
  });
}
