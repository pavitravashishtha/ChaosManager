import 'package:chaos_manager/features/expenses/logic/amount_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseRupeesToPaise', () {
    test('parses whole rupee amounts into paise', () {
      expect(parseRupeesToPaise('1'), (paise: 100, error: null));
      expect(parseRupeesToPaise('120'), (paise: 12000, error: null));
      expect(parseRupeesToPaise('  45  '), (paise: 4500, error: null));
    });

    test('parses 1 and 2 decimal places accurately without double rounding', () {
      expect(parseRupeesToPaise('49.5'), (paise: 4950, error: null));
      expect(parseRupeesToPaise('49.50'), (paise: 4950, error: null));
      expect(parseRupeesToPaise('19.99'), (paise: 1999, error: null));
      expect(parseRupeesToPaise('0.01'), (paise: 1, error: null));
      expect(parseRupeesToPaise('0.5'), (paise: 50, error: null));
      expect(parseRupeesToPaise('.75'), (paise: 75, error: null));
    });

    test('rejects empty and whitespace-only input', () {
      for (final raw in ['', '   ', '\t']) {
        final result = parseRupeesToPaise(raw);
        expect(result.paise, isNull);
        expect(result.error, isNotEmpty);
      }
    });

    test('rejects zero and negative amounts', () {
      for (final raw in ['0', '0.0', '0.00', '.0', '-10', '-0.50']) {
        final result = parseRupeesToPaise(raw);
        expect(result.paise, isNull, reason: 'input "$raw" must fail');
        expect(result.error, isNotEmpty);
      }
    });

    test('rejects more than 2 decimal places and malformed input', () {
      for (final raw in [
        '12.345',
        '0.001',
        'abc',
        '12,50',
        '1.2.3',
        '.',
        '10.',
        '₹50',
      ]) {
        final result = parseRupeesToPaise(raw);
        expect(result.paise, isNull, reason: 'input "$raw" must fail');
        expect(result.error, isNotEmpty);
      }
    });
  });

  group('formatPaiseAsRupees', () {
    test('formats whole and fractional paise values cleanly', () {
      expect(formatPaiseAsRupees(5000), '₹50');
      expect(formatPaiseAsRupees(4950), '₹49.50');
      expect(formatPaiseAsRupees(1205), '₹12.05');
      expect(formatPaiseAsRupees(1), '₹0.01');
    });
  });
}
