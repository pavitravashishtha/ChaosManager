import 'package:planner/features/expenses/logic/sms_expense_parser.dart';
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

    group('redacted real-world SMS fixtures', () {
      test('returns null for refund notices', () {
        const sms =
            'Refund Initiated: We have initiated a refund of Rs.849.0 for '
            "your Bewakoof order of Men's Grey Oversized Joggers. Please check "
            'your email for more details.';
        expect(parseSmsExpense(sms), isNull);
      });

      test('returns null for failed payment notices even when containing debited', () {
        const sms =
            'Dear <NAME>, your payment for Bacca Bucci order <ORDER_ID> could '
            'not be completed. Any amount if debited will get refunded within '
            '4-7 days. Powered by Gokwik!';
        expect(parseSmsExpense(sms), isNull);
      });

      test('parses Easebuzz amount deducted message as debit', () {
        const sms =
            'Dear Customer, Thank you for making a successful transaction. '
            'Your transaction with TXN ID: <TXN_ID> has been successfully '
            'processed. Amount deducted is Rs. 152.0 -Easebuzz';

        final parsed = parseSmsExpense(sms);

        expect(parsed, isNotNull);
        expect(parsed!.amountPaise, 15200);
        expect(parsed.isDebit, isTrue);
      });

      test('returns null for Easebuzz requested-to-pay notice', () {
        const sms =
            'Hi,You have been requested to pay an amount of 755 to <PAYEE> '
            'Please pay via <URL> Reason : Payment -Easebuzz';
        expect(parseSmsExpense(sms), isNull);
      });

      test('returns null for BHIM requested-money future-debit notice', () {
        const sms =
            '<PAYEE> has requested money from you on your BHIM app. On '
            'approving the request, INR 410.00 will be debited from your '
            'account. NPCI';
        expect(parseSmsExpense(sms), isNull);
      });

      test('parses SBI trf to payee without capturing Refno as merchant', () {
        const sms =
            'Dear UPI user A/C <ACCOUNT> debited by 1000.00 on date <DATE> '
            'trf to <PAYEE> Refno <REF_ID> If not u? call-<PHONE> for other '
            'services-<PHONE>-SBI';

        final parsed = parseSmsExpense(sms);

        expect(parsed, isNotNull);
        expect(parsed!.amountPaise, 100000);
        expect(parsed.isDebit, isTrue);
        expect(parsed.merchant, '<PAYEE>');
        expect(parsed.merchant, isNot(contains('Refno')));
        expect(parsed.merchant, isNot(contains('<REF_ID>')));

        const concreteSms =
            'Dear UPI user A/C <ACCOUNT> debited by 422.25 on date 15-Dec-26 '
            'trf to CHAI POINT Refno 634912345678 If not u? call-1800111109-SBI';
        final concreteParsed = parseSmsExpense(concreteSms);
        expect(concreteParsed, isNotNull);
        expect(concreteParsed!.amountPaise, 42225);
        expect(concreteParsed.isDebit, isTrue);
        expect(concreteParsed.merchant, 'CHAI POINT');
        expect(concreteParsed.merchant, isNot('Refno'));
        expect(concreteParsed.merchant, isNot(contains('634912345678')));
      });

      test('parses SBI credit for UPI message as credit (isDebit false)', () {
        const sms =
            'Your A/C <ACCOUNT> has credit for UPI/<REF_ID> of Rs 71.00 on '
            '<DATE>. Avl Bal Rs <BALANCE>.-SBI';

        final parsed = parseSmsExpense(sms);

        expect(parsed, isNotNull);
        expect(parsed!.amountPaise, 7100);
        expect(parsed.isDebit, isFalse);

        const concreteSms =
            'Your A/C <ACCOUNT> has credit for UPI/634998765432 of Rs 230.36 '
            'on 15-Dec-26. Avl Bal Rs 12000.00.-SBI';
        final concreteParsed = parseSmsExpense(concreteSms);
        expect(concreteParsed, isNotNull);
        expect(concreteParsed!.amountPaise, 23036);
        expect(concreteParsed.isDebit, isFalse);
      });

      test('returns null for UPI-Mandate cancellation notice', () {
        const sms =
            'Your UPI-Mandate is successfully cancelled towards <MERCHANT> '
            'for 139.00 from A/c No.<ACCOUNT>. UMN:<UMN> -SBI';
        expect(parseSmsExpense(sms), isNull);
      });

      test('returns null for loan disbursement notice', () {
        const sms =
            'Dear Customer, Loan of Rs.88200.00 disbursed from Loan A/c No '
            '<ACCOUNT> and credit to A/c No <ACCOUNT> as requested.Please '
            'contact Branch for further information-SBI';
        expect(parseSmsExpense(sms), isNull);
      });

      test('returns null for insurance certificate mailed notice', () {
        const sms =
            'Dear Customer, PNR: <PNR>; PA Insurance Certificate/s mailed; '
            'Premium Rs. 0.45. For policy & to update nominee visit <URL> '
            '-Team United India';
        expect(parseSmsExpense(sms), isNull);
      });

      test('returns null for IRCTC cancelled ticket collect-from-agent notice', () {
        const sms =
            'Your Tkt Cancelled. PNR: <PNR>, Plz collect Rs. 30 from '
            'agent-IRCTC';
        expect(parseSmsExpense(sms), isNull);
      });

      test('parses recharge message despite best offers footer', () {
        const sms =
            'Rs 249 recharged! Enjoy 1GB/Day + Unlimited Calls + 100SMS/Day. '
            'Valid for 24 Days. Click <URL> to check balance, expiry, best '
            'offers & more.';

        final parsed = parseSmsExpense(sms);

        expect(parsed, isNotNull);
        expect(parsed!.amountPaise, 24900);
        expect(parsed.isDebit, isTrue);
        expect(parsed.merchant, isNull);
      });

      test('parses amounts attached directly to currency prefix', () {
        expect(parseSmsExpense('Rs249 recharged!')?.amountPaise, 24900);
        expect(
          parseSmsExpense('Rs3399 NonstopHero Recharged!')?.amountPaise,
          339900,
        );
        expect(
          parseSmsExpense('Rs.55 Add-on Data pack recharged!')?.amountPaise,
          5500,
        );
      });

      test('parses FamPay charged message as debit', () {
        const sms =
            'You were charged Rs. 39.0 for your new higher deposit limits on '
            'FamPay.';

        final parsed = parseSmsExpense(sms);

        expect(parsed, isNotNull);
        expect(parsed!.amountPaise, 3900);
        expect(parsed.isDebit, isTrue);
      });

      test('sets paymentMethod to UPI only for UPI-style messages', () {
        const upiSms =
            'Rs.120 debited from your a/c XXX789 for UPI/P2M/ZOMATO/UPI txn.';
        const nonUpiSms =
            'Rs 1,299.00 spent on HDFC Bank Card XX5678 at AMAZON on 12-NOV-25.';

        expect(parseSmsExpense(upiSms)?.paymentMethod, 'UPI');
        expect(parseSmsExpense(nonUpiSms)?.paymentMethod, isNull);
      });
    });
  });
}
