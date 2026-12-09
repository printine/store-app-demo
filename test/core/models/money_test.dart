import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/models/money.dart';

void main() {
  group('Money formatting', () {
    test('formats zero and sub-dollar amounts with two cents digits', () {
      expect(const Money.usd(0).format(), r'$0.00');
      expect(const Money.usd(5).format(), r'$0.05');
      expect(const Money.usd(99).format(), r'$0.99');
    });

    test('formats whole dollars and groups thousands', () {
      expect(const Money.usd(100).format(), r'$1.00');
      expect(const Money.usd(12345).format(), r'$123.45');
      expect(const Money.usd(100000000).format(), r'$1,000,000.00');
      expect(const Money.usd(999999999).format(), r'$9,999,999.99');
    });

    test('formats negative adjustments without floating point rounding', () {
      expect(const Money.usd(-1).format(), r'-$0.01');
      expect(const Money.usd(-12345).format(), r'-$123.45');
    });

    test('has value equality on integer minor units', () {
      expect(const Money.usd(1200), const Money.usd(1200));
      expect(const Money.usd(1200).hashCode, const Money.usd(1200).hashCode);
      expect(const Money.usd(1200) == const Money.usd(1201), isFalse);
      expect(Money.currencyCode, 'USD');
    });
  });
}
