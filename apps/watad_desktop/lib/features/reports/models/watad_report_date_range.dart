import 'dart:math' as math;

/// Pure date-boundary helpers supporting direct `من تاريخ` / `إلى تاريخ` filtering.
abstract final class WatadReportDateRangeHelper {
  static bool matchesDateRange(
    DateTime timestamp, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (startDate != null) {
      final s = DateTime(startDate.year, startDate.month, startDate.day);
      if (timestamp.isBefore(s)) return false;
    }
    if (endDate != null) {
      final e = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
        999,
      );
      if (timestamp.isAfter(e)) return false;
    }
    return true;
  }

  static int computePeriodDays({
    DateTime? startDate,
    DateTime? endDate,
    DateTime? now,
  }) {
    if (startDate == null && endDate == null) return 30;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final s = startDate != null
        ? DateTime(startDate.year, startDate.month, startDate.day)
        : today.subtract(const Duration(days: 29));
    final e = endDate != null
        ? DateTime(endDate.year, endDate.month, endDate.day)
        : today;
    final diff = e.difference(s).inDays + 1;
    return math.max(1, diff);
  }

  static String formatYmd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
