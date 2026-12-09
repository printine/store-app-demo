/// Integer minor-unit USD money.
///
/// Formatting never goes through a floating-point value. The current product
/// contracts always use USD, so no currency conversion or locale-dependent
/// amount formatting is involved.
class Money {
  const Money.usd(this.amountMinor);

  final int amountMinor;

  static const String currencyCode = 'USD';

  String format() {
    final negative = amountMinor < 0;
    final absolute = amountMinor.abs();
    final dollars = absolute ~/ 100;
    final cents = absolute % 100;
    final grouped = _groupDigits(dollars);
    return '${negative ? '-' : ''}\$$grouped.${cents.toString().padLeft(2, '0')}';
  }

  static String _groupDigits(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is Money && other.amountMinor == amountMinor;

  @override
  int get hashCode => amountMinor.hashCode;

  @override
  String toString() => format();
}
