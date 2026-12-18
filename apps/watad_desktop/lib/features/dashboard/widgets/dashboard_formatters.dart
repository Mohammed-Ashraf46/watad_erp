/// Shared numeric/currency formatters for the Watad ERP dashboard.
abstract final class DashboardFormatters {
  static String formatEgp(double value, {bool withCurrency = true}) {
    final abs = value.abs();
    final fixed = abs.toStringAsFixed(2);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final sign = value < 0 ? '-' : '';
    final formatted = '$sign${buf.toString()}.${parts[1]}';
    return withCurrency ? '$formatted ج.م' : formatted;
  }

  static String formatCompact(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}م';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return value.toStringAsFixed(0);
  }
}
