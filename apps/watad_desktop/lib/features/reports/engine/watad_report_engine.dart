import 'package:flutter/foundation.dart';

import '../models/watad_report_column.dart';

/// Grouped section inside a [WatadReportResult].
@immutable
class WatadReportSection<T> {
  const WatadReportSection({
    required this.key,
    required this.title,
    required this.rows,
    required this.groupTotals,
  });

  final String key;
  final String title;
  final List<T> rows;
  final Map<String, double> groupTotals;
}

/// Processed tabular output containing sorted rows, optional grouped sections
/// with per-section subtotals, and overall grand totals for aggregated columns.
@immutable
class WatadReportResult<T> {
  const WatadReportResult({
    required this.flatRows,
    required this.sections,
    required this.grandTotals,
    required this.isGrouped,
  });

  final List<T> flatRows;
  final List<WatadReportSection<T>> sections;
  final Map<String, double> grandTotals;
  final bool isGrouped;

  int get totalRowCount => flatRows.length;
}

/// Pure, UI-agnostic report processing engine handling sorting, hierarchical
/// grouping with automatic subtotals, and grand totals across numeric columns.
abstract final class WatadReportEngine {
  static WatadReportResult<T> process<T>({
    required List<T> rows,
    required List<WatadReportColumn<T>> visibleColumns,
    String? sortColumnId,
    bool sortAscending = true,
    String? groupByKey,
    String Function(T row, String groupKey)? groupTitleResolver,
  }) {
    final sortCol = _findColumn(visibleColumns, sortColumnId);

    final activeGroup = groupByKey != null &&
        groupByKey.isNotEmpty &&
        groupByKey != 'none' &&
        groupTitleResolver != null;

    if (!activeGroup) {
      final sorted = _sortRows(rows, sortCol, sortAscending);
      return WatadReportResult<T>(
        flatRows: sorted,
        sections: [
          WatadReportSection<T>(
            key: '_all',
            title: '',
            rows: sorted,
            groupTotals: _computeTotals(sorted, visibleColumns),
          ),
        ],
        grandTotals: _computeTotals(sorted, visibleColumns),
        isGrouped: false,
      );
    }

    final buckets = <String, List<T>>{};
    for (final row in rows) {
      final rawTitle = groupTitleResolver(row, groupByKey).trim();
      final title = rawTitle.isEmpty ? 'غير محدد' : rawTitle;
      buckets.putIfAbsent(title, () => <T>[]).add(row);
    }

    final sections = <WatadReportSection<T>>[];
    final flat = <T>[];
    for (final entry in buckets.entries) {
      final sortedBucket = _sortRows(entry.value, sortCol, sortAscending);
      sections.add(
        WatadReportSection<T>(
          key: entry.key,
          title: entry.key,
          rows: sortedBucket,
          groupTotals: _computeTotals(sortedBucket, visibleColumns),
        ),
      );
      flat.addAll(sortedBucket);
    }

    return WatadReportResult<T>(
      flatRows: List.unmodifiable(flat),
      sections: List.unmodifiable(sections),
      grandTotals: _computeTotals(flat, visibleColumns),
      isGrouped: true,
    );
  }

  static WatadReportColumn<T>? _findColumn<T>(
    List<WatadReportColumn<T>> cols,
    String? id,
  ) {
    if (id == null || id.isEmpty) return null;
    for (final c in cols) {
      if (c.id == id) return c;
    }
    return null;
  }

  static List<T> _sortRows<T>(
    List<T> input,
    WatadReportColumn<T>? sortCol,
    bool ascending,
  ) {
    final copy = List<T>.from(input);
    if (sortCol == null) return List.unmodifiable(copy);

    copy.sort((a, b) {
      int cmp;
      if (sortCol.numericValue != null) {
        final na = sortCol.numericValue!(a);
        final nb = sortCol.numericValue!(b);
        if (na != null && nb != null) {
          cmp = na.compareTo(nb);
        } else if (na == null && nb == null) {
          cmp = 0;
        } else {
          cmp = na == null ? -1 : 1;
        }
      } else {
        cmp = sortCol
            .stringValue(a)
            .toLowerCase()
            .compareTo(sortCol.stringValue(b).toLowerCase());
      }
      return ascending ? cmp : -cmp;
    });
    return List.unmodifiable(copy);
  }

  static Map<String, double> _computeTotals<T>(
    List<T> rows,
    List<WatadReportColumn<T>> columns,
  ) {
    final totals = <String, double>{};
    for (final col in columns) {
      switch (col.aggregation) {
        case WatadReportAggregation.none:
          continue;
        case WatadReportAggregation.count:
          totals[col.id] = rows.length.toDouble();
        case WatadReportAggregation.sum:
          var sum = 0.0;
          if (col.numericValue != null) {
            for (final r in rows) {
              final v = col.numericValue!(r);
              if (v != null && v.isFinite) sum += v;
            }
          }
          totals[col.id] = sum;
        case WatadReportAggregation.average:
          var sum = 0.0;
          var count = 0;
          if (col.numericValue != null) {
            for (final r in rows) {
              final v = col.numericValue!(r);
              if (v != null && v.isFinite) {
                sum += v;
                count++;
              }
            }
          }
          totals[col.id] = count == 0 ? 0.0 : sum / count;
      }
    }
    return Map.unmodifiable(totals);
  }
}
