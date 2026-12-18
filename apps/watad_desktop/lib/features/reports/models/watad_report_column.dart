import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

/// Semantic column category displayed inside [WatadReportColumnChooserDialog].
enum WatadReportColumnCategory {
  identity('تعريفي'),
  stock('مخزون'),
  pricingCost('تسعير وتكلفة'),
  valuationProfit('تقييم وربح'),
  expiryPromo('صلاحية وعروض');

  const WatadReportColumnCategory(this.labelAr);
  final String labelAr;
}

/// Summary footer aggregation strategy for numeric report columns.
enum WatadReportAggregation {
  none,
  sum,
  average,
  count,
}

typedef WatadReportCellBuilder<T> = Widget Function(
  BuildContext context,
  T row,
  WatadReportColumn<T> column,
);

/// Declarative column definition shared by the Flutter Data Table,
/// Column Chooser, Excel Exporter, and PDF Exporter (100% WYSIWYG).
@immutable
class WatadReportColumn<T> {
  const WatadReportColumn({
    required this.id,
    required this.label,
    required this.category,
    required this.width,
    this.alignment = TextAlign.start,
    this.isNumeric = false,
    this.isCurrency = false,
    this.isPercent = false,
    this.defaultVisible = true,
    this.aggregation = WatadReportAggregation.none,
    required this.stringValue,
    this.numericValue,
    this.cellBuilder,
  });

  final String id;
  final String label;
  final WatadReportColumnCategory category;
  final double width;
  final TextAlign alignment;
  final bool isNumeric;
  final bool isCurrency;
  final bool isPercent;
  final bool defaultVisible;
  final WatadReportAggregation aggregation;
  final String Function(T row) stringValue;
  final double? Function(T row)? numericValue;
  final WatadReportCellBuilder<T>? cellBuilder;

  /// Formats aggregated section/grand totals cleanly with tabular figures rules.
  String formatTotal(double value) {
    if (aggregation == WatadReportAggregation.count) {
      return _formatGroupedNumber(value, decimals: 0);
    }
    if (isCurrency) {
      return '${_formatGroupedNumber(value, decimals: 2)} ج.م';
    }
    if (isPercent) {
      return '${_formatGroupedNumber(value, decimals: 1)}%';
    }
    final decimals = value % 1 == 0 ? 0 : 2;
    return _formatGroupedNumber(value, decimals: decimals);
  }

  /// Default high-density matte cell builder used when [cellBuilder] is omitted.
  Widget buildDefaultCell(BuildContext context, T row) {
    if (cellBuilder != null) {
      return cellBuilder!(context, row, this);
    }
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final text = stringValue(row);
    final baseStyle = textTheme.bodySmall?.copyWith(
      color: colors.textPrimary,
      fontWeight: isNumeric ? FontWeight.w600 : FontWeight.w500,
      fontSize: 12,
    );
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: alignment,
      style: isNumeric ? context.tabularStyle(baseStyle) : baseStyle,
    );
  }

  static String _formatGroupedNumber(double value, {int decimals = 2}) {
    final abs = value.abs();
    final fixed = abs.toStringAsFixed(decimals);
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
    return decimals > 0
        ? '$sign${buf.toString()}.${parts[1]}'
        : '$sign${buf.toString()}';
  }
}
