/// Number, unit, and dimension formatters for the Terra Atelier voice.
///
/// Formats currency in Indian numbering INR (`₹18,295.20`), area in `sq.ft`
/// with two decimal places, and ceramic dimensions with `×` in `mm`.
class TerraFormat {
  const TerraFormat._();

  /// Formats [amount] in Indian Rupees with Indian digit grouping (`1,23,456.78`).
  static String inr(double amount, {int decimals = 2}) {
    final safe = amount.isNaN || amount.isInfinite ? 0.0 : amount;
    final isNegative = safe < 0;
    final absValue = safe.abs();
    final fixed = absValue.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts.first;
    final formattedInt = _groupIndianDigits(intPart);
    final sign = isNegative ? '-' : '';
    if (parts.length == 2 && decimals > 0) {
      return '$sign₹$formattedInt.${parts[1]}';
    }
    return '$sign₹$formattedInt';
  }

  static String _groupIndianDigits(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    final leading = digits.substring(0, digits.length - 3);
    final buffer = StringBuffer();
    for (var i = 0; i < leading.length; i++) {
      final remaining = leading.length - i;
      buffer.write(leading[i]);
      if (remaining > 1 && remaining.isOdd) {
        buffer.write(',');
      }
    }
    return '${buffer.toString()},$lastThree';
  }

  /// Formats [sqFt] with two decimal places followed by `sq.ft`.
  static String sqFt(double sqFt) {
    final safe = sqFt.isNaN || sqFt.isInfinite ? 0.0 : sqFt;
    return '${safe.toStringAsFixed(2)} sq.ft';
  }

  /// Formats tile dimensions cleanly as `600 × 600 mm`.
  static String dimensionsMm(int widthMm, int heightMm) {
    return '$widthMm × $heightMm mm';
  }

  /// Normalizes stored dimension strings like `600x1200 mm` to `600 × 1200 mm`.
  static String formatSizeLabel(String sizeLabel) {
    return sizeLabel.replaceAll(RegExp(r'\s*[xX×]\s*'), ' × ');
  }
}
