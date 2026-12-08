import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/utils/duration_formatter.dart';

void main() {
  group('DurationFormatter Unit Tests', () {
    test('formatShort handles boundary minutes correctly', () {
      expect(DurationFormatter.formatShort(0), equals(''));
      expect(DurationFormatter.formatShort(-10), equals(''));
      expect(DurationFormatter.formatShort(45), equals('45m'));
      expect(DurationFormatter.formatShort(60), equals('1h'));
      expect(DurationFormatter.formatShort(75), equals('1h 15m'));
      expect(DurationFormatter.formatShort(90), equals('1.5h'));
      expect(DurationFormatter.formatShort(135), equals('2h 15m'));
      expect(DurationFormatter.formatShort(180), equals('3h'));
      expect(DurationFormatter.formatShort(210), equals('3.5h'));
    });

    test('formatLong handles boundary minutes correctly', () {
      expect(DurationFormatter.formatLong(0), equals('0 mins'));
      expect(DurationFormatter.formatLong(45), equals('45 mins'));
      expect(DurationFormatter.formatLong(60), equals('1 hrs'));
      expect(DurationFormatter.formatLong(90), equals('1 hrs 30 mins'));
    });
  });
}
