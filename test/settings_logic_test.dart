import 'package:chaos_manager/features/expenses/logic/settings_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatPaise', () {
    test('formats zero, sub-rupee, normal, large, and negative amounts', () {
      expect(formatPaise(0, currencySymbol: '₹'), '₹0.00');
      expect(formatPaise(5, currencySymbol: '₹'), '₹0.05');
      expect(formatPaise(50, currencySymbol: '₹'), '₹0.50');
      expect(formatPaise(100, currencySymbol: '₹'), '₹1.00');
      expect(formatPaise(84050, currencySymbol: '₹'), '₹840.50');
      expect(formatPaise(123456789, currencySymbol: '₹'), '₹1234567.89');
      expect(formatPaise(-5000, currencySymbol: '₹'), '-₹50.00');
      expect(formatPaise(-5, currencySymbol: '₹'), '-₹0.05');
      expect(formatPaise(1250, currencySymbol: r'$'), r'$12.50');
    });
  });

  group('startOfWeek', () {
    test('returns midnight of most recent matching weekday for all 7 start days', () {
      // 2026-12-30 is a Wednesday (weekday == 3), with a non-midnight time.
      final wednesday = DateTime(2026, 12, 30, 14, 45, 30);
      expect(wednesday.weekday, DateTime.wednesday);

      final expectedByStartDay = <int, DateTime>{
        DateTime.monday: DateTime(2026, 12, 28),
        DateTime.tuesday: DateTime(2026, 12, 29),
        DateTime.wednesday: DateTime(2026, 12, 30),
        DateTime.thursday: DateTime(2026, 12, 24),
        DateTime.friday: DateTime(2026, 12, 25),
        DateTime.saturday: DateTime(2026, 12, 26),
        DateTime.sunday: DateTime(2026, 12, 27),
      };

      for (final entry in expectedByStartDay.entries) {
        final actual = startOfWeek(wednesday, weekStartDay: entry.key);
        expect(
          actual,
          entry.value,
          reason: 'weekStartDay=${entry.key} failed',
        );
        expect(actual.weekday, entry.key);
        expect(actual.hour, 0);
        expect(actual.minute, 0);
        expect(actual.second, 0);
      }
    });

    test('rejects invalid weekStartDay outside 1..7', () {
      final date = DateTime(2026, 12, 30);
      expect(() => startOfWeek(date, weekStartDay: 0), throwsRangeError);
      expect(() => startOfWeek(date, weekStartDay: 8), throwsRangeError);
    });
  });

  group('weekRangeFor', () {
    test('computes full 7-day range spanning a month and year boundary', () {
      // Thursday 2026-12-31 with Monday start -> Mon 2026-12-28 .. Sun 2027-01-03.
      final range = weekRangeFor(
        DateTime(2026, 12, 31, 23, 59),
        weekStartDay: DateTime.monday,
      );

      expect(range.start, DateTime(2026, 12, 28));
      expect(range.end, DateTime(2027, 1, 3));
      expect(range.start.weekday, DateTime.monday);
      expect(range.end.weekday, DateTime.sunday);

      // Sunday 2027-01-03 with Sunday start -> Sun 2027-01-03 .. Sat 2027-01-09.
      final sundayStart = weekRangeFor(
        DateTime(2027, 1, 3),
        weekStartDay: DateTime.sunday,
      );
      expect(sundayStart.start, DateTime(2027, 1, 3));
      expect(sundayStart.end, DateTime(2027, 1, 9));
    });
  });
}
