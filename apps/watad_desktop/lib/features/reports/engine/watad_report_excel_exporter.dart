import 'dart:typed_data';
import 'dart:ui' show TextAlign;

import 'package:excel/excel.dart';

import '../models/watad_report_column.dart';
import 'watad_report_engine.dart';

/// Pure WYSIWYG Excel (.xlsx) generator exporting strictly [visibleColumns]
/// in their live UI order with RTL worksheet direction, native numeric cells,
/// group headers/subtotals, and overall grand totals.
abstract final class WatadReportExcelExporter {
  static Uint8List buildXlsxBytes<T>({
    required String reportTitle,
    required String sheetName,
    required Map<String, String> activeFiltersSummary,
    required List<WatadReportColumn<T>> visibleColumns,
    required WatadReportResult<T> result,
    String storeName = 'مول البركة',
    DateTime? exportedAt,
  }) {
    final excel = Excel.createExcel();
    final safeSheetName = _sanitizeSheetName(sheetName);
    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != safeSheetName) {
      excel.rename(defaultSheet, safeSheetName);
    }
    final sheet = excel[safeSheetName];
    sheet.isRTL = true;

    final cols = visibleColumns;
    if (cols.isEmpty) {
      final raw = excel.encode() ?? const <int>[];
      return Uint8List.fromList(raw);
    }
    final lastColIdx = cols.length - 1;
    final stamp = _formatTimestamp(exportedAt ?? DateTime.now());

    // Set readable Excel column widths proportionally to UI widths
    for (var c = 0; c < cols.length; c++) {
      final charWidth = (cols[c].width / 6.5).clamp(12.0, 42.0);
      sheet.setColumnWidth(c, charWidth);
    }

    final titleStyle = CellStyle(
      bold: true,
      fontSize: 13,
      fontColorHex: ExcelColor.fromHexString('#0F172A'),
      backgroundColorHex: ExcelColor.fromHexString('#F1F5F9'),
      horizontalAlign: HorizontalAlign.Right,
      verticalAlign: VerticalAlign.Center,
    );
    final metaStyle = CellStyle(
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('#475569'),
      horizontalAlign: HorizontalAlign.Right,
      verticalAlign: VerticalAlign.Center,
    );
    final headerStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      backgroundColorHex: ExcelColor.fromHexString('#1E3A8A'),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );
    final groupHeaderStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('#1E293B'),
      backgroundColorHex: ExcelColor.fromHexString('#E2E8F0'),
      horizontalAlign: HorizontalAlign.Right,
      verticalAlign: VerticalAlign.Center,
    );
    final subtotalLabelStyle = CellStyle(
      bold: true,
      fontSize: 10,
      fontColorHex: ExcelColor.fromHexString('#1E3A8A'),
      backgroundColorHex: ExcelColor.fromHexString('#EFF6FF'),
      horizontalAlign: HorizontalAlign.Right,
      verticalAlign: VerticalAlign.Center,
    );
    final grandLabelStyle = CellStyle(
      bold: true,
      fontSize: 11,
      fontColorHex: ExcelColor.fromHexString('#065F46'),
      backgroundColorHex: ExcelColor.fromHexString('#D1FAE5'),
      horizontalAlign: HorizontalAlign.Right,
      verticalAlign: VerticalAlign.Center,
    );

    // Row 0: Store + Report Title
    _writeMergedBanner(
      sheet: sheet,
      rowIndex: 0,
      lastColIdx: lastColIdx,
      text: '$storeName  —  $reportTitle',
      style: titleStyle,
      height: 28,
    );

    // Row 1: Filters & Timestamp
    final filterParts = [
      for (final e in activeFiltersSummary.entries) '${e.key}: ${e.value}',
    ];
    final filtersText = filterParts.isEmpty
        ? 'الفلاتر: الافتراضي (الكل)'
        : 'الفلاتر: ${filterParts.join('  •  ')}';
    _writeMergedBanner(
      sheet: sheet,
      rowIndex: 1,
      lastColIdx: lastColIdx,
      text: 'تاريخ التصدير: $stamp  |  $filtersText',
      style: metaStyle,
      height: 22,
    );

    // Row 2: Summary Strip
    _writeMergedBanner(
      sheet: sheet,
      rowIndex: 2,
      lastColIdx: lastColIdx,
      text:
          'إجمالي السجلات: ${result.totalRowCount}  |  الأعمدة الظاهرة: ${cols.length}',
      style: metaStyle,
      height: 20,
    );

    // Row 3: Exact Column Headers (WYSIWYG order)
    sheet.setRowHeight(3, 24);
    for (var c = 0; c < cols.length; c++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3),
        TextCellValue(cols[c].label),
        cellStyle: headerStyle,
      );
    }

    var rowIdx = 4;
    if (result.isGrouped) {
      for (final section in result.sections) {
        _writeMergedBanner(
          sheet: sheet,
          rowIndex: rowIdx,
          lastColIdx: lastColIdx,
          text: '${section.title} (${section.rows.length})',
          style: groupHeaderStyle,
          height: 22,
        );
        rowIdx++;

        for (var i = 0; i < section.rows.length; i++) {
          _writeDataRow(
            sheet: sheet,
            rowIndex: rowIdx,
            cols: cols,
            row: section.rows[i],
            shaded: i.isOdd,
          );
          rowIdx++;
        }

        _writeSummaryRow(
          sheet: sheet,
          rowIndex: rowIdx,
          cols: cols,
          label: 'مجموع ${section.title}',
          totals: section.groupTotals,
          baseStyle: subtotalLabelStyle,
          bgHex: '#EFF6FF',
          fgHex: '#1E3A8A',
        );
        rowIdx++;
      }
    } else {
      for (var i = 0; i < result.flatRows.length; i++) {
        _writeDataRow(
          sheet: sheet,
          rowIndex: rowIdx,
          cols: cols,
          row: result.flatRows[i],
          shaded: i.isOdd,
        );
        rowIdx++;
      }
    }

    // Grand Totals row at bottom
    if (result.flatRows.isNotEmpty) {
      _writeSummaryRow(
        sheet: sheet,
        rowIndex: rowIdx,
        cols: cols,
        label: 'الإجمالي العام (${result.totalRowCount})',
        totals: result.grandTotals,
        baseStyle: grandLabelStyle,
        bgHex: '#D1FAE5',
        fgHex: '#065F46',
      );
    }

    final encoded = excel.encode() ?? const <int>[];
    return Uint8List.fromList(encoded);
  }

  static void _writeMergedBanner({
    required Sheet sheet,
    required int rowIndex,
    required int lastColIdx,
    required String text,
    required CellStyle style,
    required double height,
  }) {
    sheet.setRowHeight(rowIndex, height);
    if (lastColIdx > 0) {
      sheet.merge(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
        CellIndex.indexByColumnRow(columnIndex: lastColIdx, rowIndex: rowIndex),
      );
    }
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
      TextCellValue(text),
      cellStyle: style,
    );
  }

  static void _writeDataRow<T>({
    required Sheet sheet,
    required int rowIndex,
    required List<WatadReportColumn<T>> cols,
    required T row,
    required bool shaded,
  }) {
    sheet.setRowHeight(rowIndex, 20);
    final bgHex = shaded ? '#F8FAFC' : '#FFFFFF';
    for (var c = 0; c < cols.length; c++) {
      final col = cols[c];
      final numVal = col.numericValue?.call(row);
      final align = col.isNumeric
          ? HorizontalAlign.Right
          : (col.alignment == TextAlign.center
              ? HorizontalAlign.Center
              : HorizontalAlign.Right);

      if (col.isNumeric && numVal != null && numVal.isFinite) {
        final numFormat = col.isCurrency || numVal % 1 != 0
            ? NumFormat.standard_2
            : NumFormat.standard_0;
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex),
          DoubleCellValue(numVal),
          cellStyle: CellStyle(
            fontSize: 10,
            backgroundColorHex: ExcelColor.fromHexString(bgHex),
            horizontalAlign: align,
            verticalAlign: VerticalAlign.Center,
            numberFormat: numFormat,
          ),
        );
      } else {
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex),
          TextCellValue(col.stringValue(row)),
          cellStyle: CellStyle(
            fontSize: 10,
            backgroundColorHex: ExcelColor.fromHexString(bgHex),
            horizontalAlign: align,
            verticalAlign: VerticalAlign.Center,
          ),
        );
      }
    }
  }

  static void _writeSummaryRow<T>({
    required Sheet sheet,
    required int rowIndex,
    required List<WatadReportColumn<T>> cols,
    required String label,
    required Map<String, double> totals,
    required CellStyle baseStyle,
    required String bgHex,
    required String fgHex,
  }) {
    sheet.setRowHeight(rowIndex, 22);
    for (var c = 0; c < cols.length; c++) {
      final col = cols[c];
      final idx = CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex);
      if (c == 0) {
        sheet.updateCell(idx, TextCellValue(label), cellStyle: baseStyle);
        continue;
      }
      final val = totals[col.id];
      if (val != null && col.aggregation != WatadReportAggregation.none) {
        final numFormat = col.isCurrency || val % 1 != 0
            ? NumFormat.standard_2
            : NumFormat.standard_0;
        sheet.updateCell(
          idx,
          DoubleCellValue(val),
          cellStyle: CellStyle(
            bold: true,
            fontSize: 10,
            fontColorHex: ExcelColor.fromHexString(fgHex),
            backgroundColorHex: ExcelColor.fromHexString(bgHex),
            horizontalAlign: HorizontalAlign.Right,
            verticalAlign: VerticalAlign.Center,
            numberFormat: numFormat,
          ),
        );
      } else {
        sheet.updateCell(idx, TextCellValue(''), cellStyle: baseStyle);
      }
    }
  }

  static String _sanitizeSheetName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[:\\/?*\[\]]'), ' ').trim();
    if (cleaned.isEmpty) return 'تقرير';
    return cleaned.length > 31 ? cleaned.substring(0, 31) : cleaned;
  }

  static String _formatTimestamp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}
