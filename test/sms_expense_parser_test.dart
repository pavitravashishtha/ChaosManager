import 'package:chaos_manager/features/expenses/logic/sms_expense_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseSmsExpense', () {
    test('parses SBI-style debit SMS with transfer to merchant', () {
      const sms =
          'Dear Customer, Rs.450.00 debited from a/c XX1234 on 15-Nov-25 '
          'transfer to SWIGGY. If not done by you, call 1800XXXXXXX. -SBI';

      final parsed = parseSmsExpense(sms);

      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 45000);
      expect(parsed.isDebit, isTrue);
      expect(parsed.merchant, 'SWIGGY');
      expect(parsed.rawText, sms);
    });

    test('parses HDFC-style card spend SMS with comma amount and at merchant', () {
      const sms =
          'Rs 1,299.00 spent on HDFC Bank Card XX5678 at AMAZON on 12-NOV-25. '
          'Avl Lmt Rs 45,000.00';

      final parsed = parseSmsExpense(sms);

      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 129900);
      expect(parsed.isDebit, isTrue);
      expect(parsed.merchant, 'AMAZON');
      expect(parsed.rawText, sms);
    });

    test('parses ICICI UPI-style SMS extracting merchant from UPI path', () {
      const sms =
          'Rs.120 debited from your a/c XXX789 for UPI/P2M/ZOMATO/UPI txn on '
          '20-11-25. Not you? Call 18001234567';

      final parsed = parseSmsExpense(sms);

      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 12000);
      expect(parsed.isDebit, isTrue);
      expect(parsed.merchant, 'ZOMATO');
      expect(parsed.rawText, sms);
    });

    test('parses credit SMS with isDebit false', () {
      const sms =
          'Rs.5,000.00 credited to a/c XX1234 on 01-Dec-25 by NEFT from '
          'EMPLOYER NAME';

      final parsed = parseSmsExpense(sms);

      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 500000);
      expect(parsed.isDebit, isFalse);
      expect(parsed.merchant, 'EMPLOYER NAME');
      expect(parsed.rawText, sms);
    });

    test('parses GPay/PhonePe-style paid message', () {
      const sms = 'You paid Rs.249 to Swiggy using UPI';

      final parsed = parseSmsExpense(sms);

      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 24900);
      expect(parsed.isDebit, isTrue);
      expect(parsed.merchant, 'Swiggy');
      expect(parsed.rawText, sms);
    });

    test('supports INR and rupee symbol formats and defaults ambiguous polarity to debit', () {
      const inrSms = 'INR 1,234.50 alert for purchase at METRO MART';
      final inrParsed = parseSmsExpense(inrSms);
      expect(inrParsed, isNotNull);
      expect(inrParsed!.amountPaise, 123450);
      expect(inrParsed.isDebit, isTrue);
      expect(inrParsed.merchant, 'METRO MART');

      const symbolSms = 'Transaction of ₹99 on your card';
      final symbolParsed = parseSmsExpense(symbolSms);
      expect(symbolParsed, isNotNull);
      expect(symbolParsed!.amountPaise, 9900);
      expect(symbolParsed.isDebit, isTrue);
      expect(symbolParsed.merchant, isNull);
    });

    test('returns null for OTP messages', () {
      const sms = '123456 is your OTP for login. Do not share with anyone.';
      expect(parseSmsExpense(sms), isNull);
    });

    test('returns null for promotional messages', () {
      const sms =
          'Get 50% cashback upto Rs.500 on your next UPI payment! '
          'Offer valid till 31-Dec.';
      expect(parseSmsExpense(sms), isNull);
    });

    test('returns null for self-transfers', () {
      const sms =
          'Rs.10,000 transferred from a/c XX1234 to a/c XX5678 (self).';
      expect(parseSmsExpense(sms), isNull);
    });

    test('returns null for ATM withdrawals', () {
      const sms =
          'Rs.2,000 withdrawn from ATM XX1234 using card XX5678 on 10-Nov-25.';
      expect(parseSmsExpense(sms), isNull);
    });

    test('returns null for credit card bill payments', () {
      const sms =
          'Your HDFC Credit Card payment of Rs.15,000 has been received. '
          'Thank you.';
      expect(parseSmsExpense(sms), isNull);
    });

    test('parses transaction with no clear merchant as merchant null', () {
      const sms = 'Rs.300 debited from a/c XX1234 on 05-Dec-25.';

      final parsed = parseSmsExpense(sms);

      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 30000);
      expect(parsed.isDebit, isTrue);
      expect(parsed.merchant, isNull);
      expect(parsed.rawText, sms);
    });

    test('returns null for unrelated text with no rupee amount', () {
      const sms = 'Your package has been delivered.';
      expect(parseSmsExpense(sms), isNull);
      expect(parseSmsExpense('   '), isNull);
    });
  });
}
