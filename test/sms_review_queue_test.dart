import 'package:planner/features/expenses/sms/sms_inbox_reader.dart';
import 'package:planner/features/expenses/sms/sms_review_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'buildReviewQueue keeps debits newest-first and excludes credits, OTPs, and promos',
    () async {
      final repo = FakeReviewedSmsContract();
      final messages = [
        RawSmsMessage(
          sender: 'VM-HDFCBK',
          body: '123456 is your OTP for login. Do not share with anyone.',
          timestamp: DateTime.utc(2025, 11, 15, 8, 0),
        ),
        RawSmsMessage(
          sender: 'AD-SBIUPI',
          body:
              'Dear Customer, Rs.450.00 debited from a/c XX1234 on 15-Nov-25 transfer to SWIGGY. -SBI',
          timestamp: DateTime.utc(2025, 11, 15, 10, 0),
        ),
        RawSmsMessage(
          sender: 'VM-HDFCBK',
          body:
              'Rs.5,000.00 credited to a/c XX1234 on 15-Nov-25 by NEFT from EMPLOYER',
          timestamp: DateTime.utc(2025, 11, 15, 11, 0),
        ),
        RawSmsMessage(
          sender: 'AX-PROMO',
          body:
              'Get 50% off cashback upto Rs.500 on your next UPI payment! Offer valid till 31-Dec.',
          timestamp: DateTime.utc(2025, 11, 15, 12, 0),
        ),
        RawSmsMessage(
          sender: 'JD-ICICIB',
          body:
              'Rs 1,299.00 spent on HDFC Bank Card XX5678 at AMAZON on 15-NOV-25.',
          timestamp: DateTime.utc(2025, 11, 15, 14, 0),
        ),
      ];

      final queue = await buildReviewQueue(messages, repo);

      expect(queue.length, 2);
      expect(queue[0].parsed.amountPaise, 129900);
      expect(queue[0].parsed.merchant, 'AMAZON');
      expect(queue[0].decision, ReviewDecision.pending);
      expect(queue[1].parsed.amountPaise, 45000);
      expect(queue[1].parsed.merchant, 'SWIGGY');
    },
  );

  test(
    'buildReviewQueue excludes messages already recorded as approved',
    () async {
      final repo = FakeReviewedSmsContract();
      final msg = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'Rs.450.00 debited from a/c XX1234 transfer to SWIGGY.',
        timestamp: DateTime.utc(2025, 11, 15, 10, 0),
      );

      final firstRun = await buildReviewQueue([msg], repo);
      expect(firstRun.length, 1);

      await repo.recordDecision(firstRun.single.key, ReviewDecision.approved);
      final decidedKeys = await repo.getAllDecidedKeys();
      expect(decidedKeys, [keyFor(msg)]);

      final secondRun = await buildReviewQueue([msg], repo);
      expect(secondRun, isEmpty);
    },
  );

  test(
    'buildReviewQueue excludes messages already recorded as skipped',
    () async {
      final repo = FakeReviewedSmsContract();
      final msg = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'Rs.250.00 spent at CAFE COFFEE DAY on 15-Nov-25.',
        timestamp: DateTime.utc(2025, 11, 15, 12, 30),
      );

      await repo.recordDecision(keyFor(msg), ReviewDecision.skipped);
      final queue = await buildReviewQueue([msg], repo);

      expect(queue, isEmpty);
    },
  );

  test(
    'keyFor is stable across identical messages and distinct when body differs',
    () {
      final ts = DateTime.utc(2025, 11, 15, 10, 0);
      final a1 = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'Rs.450.00 debited from a/c XX1234 transfer to SWIGGY.',
        timestamp: ts,
      );
      final a2 = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'Rs.450.00 debited from a/c XX1234 transfer to SWIGGY.',
        timestamp: ts,
      );
      final differentBody = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'Rs.451.00 debited from a/c XX1234 transfer to SWIGGY.',
        timestamp: ts,
      );

      final k1 = keyFor(a1);
      final k2 = keyFor(a2);
      final k3 = keyFor(differentBody);

      expect(k1, k2);
      expect(k1.bodyHash, k2.bodyHash);
      expect(k1.hashCode, k2.hashCode);
      expect(k1, isNot(k3));
      expect(k1.bodyHash, isNot(k3.bodyHash));
    },
  );

  test(
    'draftExpenseFrom uses merchant directly when present and truncates long body at 60 chars otherwise',
    () async {
      final repo = FakeReviewedSmsContract();
      final withMerchant = RawSmsMessage(
        sender: 'VM-HDFCBK',
        body: 'Rs 1,299.00 spent on HDFC Card XX5678 at AMAZON on 12-NOV-25.',
        timestamp: DateTime.utc(2025, 11, 12, 18, 45),
      );
      const longNoMerchantBody =
          'Rs.300 debited from a/c XX1234 on 05-Dec-25 for an unspecified local counter payment with extra ref info.';
      final withoutMerchant = RawSmsMessage(
        sender: 'VM-HDFCBK',
        body: longNoMerchantBody,
        timestamp: DateTime.utc(2025, 12, 5, 22, 15),
      );

      final queue = await buildReviewQueue([withMerchant, withoutMerchant], repo);
      // newest first -> withoutMerchant is index 0, withMerchant is index 1
      final noMerchantDraft = draftExpenseFrom(queue[0]);
      final merchantDraft = draftExpenseFrom(
        queue[1],
        tagId: 'tag-shopping',
        isFixedCost: true,
      );

      expect(merchantDraft.amountPaise, 129900);
      expect(merchantDraft.note, 'AMAZON');
      expect(merchantDraft.tagId, 'tag-shopping');
      expect(merchantDraft.isFixedCost, isTrue);
      expect(merchantDraft.deleted, isFalse);

      expect(noMerchantDraft.amountPaise, 30000);
      expect(noMerchantDraft.tagId, isNull);
      expect(noMerchantDraft.isFixedCost, isFalse);
      expect(
        noMerchantDraft.note,
        '${longNoMerchantBody.substring(0, 60)}...',
      );
      expect(noMerchantDraft.note!.length, 63);
    },
  );

  test(
    'draftExpenseFrom uses SMS own date truncated to midnight instead of DateTime.now()',
    () async {
      final repo = FakeReviewedSmsContract();
      final smsTimestamp = DateTime.utc(2024, 3, 19, 23, 59, 45);
      final msg = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'Rs.199.00 debited from a/c XX1234 transfer to ZOMATO.',
        timestamp: smsTimestamp,
      );

      final queue = await buildReviewQueue([msg], repo);
      final draft = draftExpenseFrom(queue.single);

      expect(draft.date, DateTime.utc(2024, 3, 19));
      expect(draft.date.hour, 0);
      expect(draft.date.minute, 0);
      expect(draft.date.second, 0);
      expect(draft.id, isNotEmpty);
      expect(draft.updatedAt.isUtc, isTrue);
    },
  );

  test(
    'draftExpenseFrom sets paymentMethod to UPI for UPI SMS and null otherwise',
    () async {
      final repo = FakeReviewedSmsContract();
      final upiMsg = RawSmsMessage(
        sender: 'AD-SBIUPI',
        body: 'You paid Rs.249 to Swiggy using UPI.',
        timestamp: DateTime.utc(2025, 11, 16, 12, 0),
      );
      final cardMsg = RawSmsMessage(
        sender: 'VM-HDFCBK',
        body: 'Rs 1,299.00 spent on HDFC Card XX5678 at AMAZON on 12-NOV-25.',
        timestamp: DateTime.utc(2025, 11, 12, 18, 0),
      );

      final queue = await buildReviewQueue([upiMsg, cardMsg], repo);
      // newest first -> upiMsg at index 0, cardMsg at index 1
      final upiDraft = draftExpenseFrom(queue[0]);
      final cardDraft = draftExpenseFrom(queue[1]);

      expect(upiDraft.paymentMethod, 'UPI');
      expect(cardDraft.paymentMethod, isNull);
    },
  );
}
