import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/utils/format_time.dart';
import 'package:driverguard/utils/phone_utils.dart';

void main() {
  group('formatDuration', () {
    test('formats HH:MM:SS', () {
      expect(formatDuration(0), '00:00:00');
      expect(formatDuration(999), '00:00:00');
      expect(formatDuration(61000), '00:01:01');
      expect(formatDuration(3661000), '01:01:01');
    });

    test('does not wrap at 24 hours and clamps negatives', () {
      expect(formatDuration(25 * 3600 * 1000), '25:00:00');
      expect(formatDuration(-5000), '00:00:00');
    });
  });

  group('formatTimestamp', () {
    test('uses local time as YYYY-MM-DD HH:MM:SS', () {
      final ms = DateTime(2026, 3, 5, 7, 8, 9).millisecondsSinceEpoch;
      expect(formatTimestamp(ms), '2026-03-05 07:08:09');
    });
  });

  group('formatPercentage', () {
    test('defaults to one decimal', () {
      expect(formatPercentage(0.153), '15.3%');
      expect(formatPercentage(0), '0.0%');
    });

    test('honours the digits argument', () {
      expect(formatPercentage(0.5, 0), '50%');
      expect(formatPercentage(0.12345, 2), '12.35%');
    });
  });

  group('phone helpers', () {
    test('normalizePhone keeps digits and prefixes +', () {
      expect(normalizePhone('+212 600-000000'), '+212600000000');
      expect(normalizePhone('212600000000'), '+212600000000');
      expect(normalizePhone('(0)6 00.00.00.00'), '+0600000000');
    });

    test('isValidPhone accepts 8-15 digits after +', () {
      expect(isValidPhone('+212600000000'), isTrue);
      expect(isValidPhone('+12345678'), isTrue);
      expect(isValidPhone('+1234567'), isFalse);
      expect(isValidPhone('+1234567890123456'), isFalse);
      expect(isValidPhone('212600000000'), isFalse);
      expect(isValidPhone('+'), isFalse);
    });

    test('sanitizeDialable strips cosmetic separators only', () {
      expect(sanitizeDialable('+212 600 000000'), '+212600000000');
      expect(sanitizeDialable('(06) 00-00.00.00'), '0600000000');
      expect(sanitizeDialable('*123#'), '*123#');
    });
  });
}
