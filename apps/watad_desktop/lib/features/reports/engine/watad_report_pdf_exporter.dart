import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../printing/engine/watad_pdf_engine.dart';
import '../models/watad_report_column.dart';
import 'watad_report_engine.dart';

/// Pure WYSIWYG Arabic RTL PDF report generator reusing offline Cairo `.ttf`
/// fonts from [WatadPdfEngine], with automatic Portrait/Landscape orientation,
/// repeating multi-page table headers, group sections, and grand totals.
abstract final class WatadReportPdfExporter {
  static PdfPageFormat resolvePageFormat(
    List<WatadReportColumn<dynamic>> visibleColumns,
  ) {
    return visibleColumns.length <= 7
        ? PdfPageFormat.a4
        : PdfPageFormat.a4.landscape;
  }

  static Future<Uint8List> buildPdfBytes<T>({
    required String reportTitle,
    required Map<String, String> activeFiltersSummary,
    required List<WatadReportColumn<T>> visibleColumns,
    required WatadReportResult<T> result,
    String storeName = 'مول البركة',
    DateTime? generatedAt,
  }) async {
    final fonts = await WatadPdfEngine.loadArabicFonts();
    final theme = pw.ThemeData.withFont(
      base: fonts.base,
      bold: fonts.bold,
    );
    final pageFormat = resolvePageFormat(visibleColumns);
    final stamp = _formatTimestamp(generatedAt ?? DateTime.now());
    final colCount = visibleColumns.length;
    final fontSize = colCount <= 7
        ? 8.5
        : (colCount <= 12 ? 7.2 : 6.1);

    // Reverse columns visually for pw.Table so column 0 sits on the far RIGHT
    // under Arabic RTL reading order.
    final rtlCols = visibleColumns.reversed.toList(growable: false);
    final columnWidths = <int, pw.TableColumnWidth>{
      for (var i = 0; i < rtlCols.length; i++)
        i: pw.FlexColumnWidth(rtlCols[i].width.clamp(65.0, 260.0)),
    };

    final doc = pw.Document(
      theme: theme,
      title: reportTitle,
      author: storeName,
    );

    final filterText = activeFiltersSummary.isEmpty
        ? 'الفلاتر: جميع البيانات'
        : [
            for (final e in activeFiltersSummary.entries) '${e.key}: ${e.value}',
          ].join('  •  ');

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.fromLTRB(20, 18, 20, 22),
        textDirection: pw.TextDirection.rtl,
        header: (ctx) => _buildHeader(
          storeName: storeName,
          reportTitle: reportTitle,
          stamp: stamp,
          filterText: filterText,
          totalRowCount: result.totalRowCount,
          visibleColCount: visibleColumns.length,
        ),
        footer: (ctx) => _buildFooter(ctx),
        build: (ctx) {
          if (visibleColumns.isEmpty || result.totalRowCount == 0) {
            return [
              pw.Container(
                padding: const pw.EdgeInsets.all(24),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8FAFC'),
                  border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1')),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  'لا توجد بيانات مطابقة للمعايير المحددة في التقرير.',
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: 10,
                    color: PdfColor.fromHex('#475569'),
                  ),
                ),
              ),
            ];
          }

          final widgets = <pw.Widget>[];

          if (result.isGrouped) {
            for (final section in result.sections) {
              widgets.add(
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 6, bottom: 2),
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#E2E8F0'),
                    border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1')),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        '${section.title}  (${section.rows.length} سطر)',
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: fontSize + 1.0,
                          color: PdfColor.fromHex('#0F172A'),
                        ),
                      ),
                      pw.Text(
                        _inlineTotalsText(visibleColumns, section.groupTotals),
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: fontSize,
                          color: PdfColor.fromHex('#1E3A8A'),
                        ),
                      ),
                    ],
                  ),
                ),
              );

              widgets.add(
                _buildTable(
                  rtlCols: rtlCols,
                  columnWidths: columnWidths,
                  rows: section.rows,
                  totalsRow: section.groupTotals,
                  totalsLabel: 'مجموع القسم',
                  fontSize: fontSize,
                  fonts: fonts,
                  isGrandTotalStyle: false,
                ),
              );
              widgets.add(pw.SizedBox(height: 6));
            }

            // Overall Grand Totals strip at end of grouped report
            widgets.add(
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 4),
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#ECFDF5'),
                  border: pw.Border.all(
                    color: PdfColor.fromHex('#10B981'),
                    width: 1,
                  ),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'الإجمالي العام للتقرير (${result.totalRowCount} سطر)',
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: fontSize + 1.2,
                        color: PdfColor.fromHex('#065F46'),
                      ),
                    ),
                    pw.Text(
                      _inlineTotalsText(visibleColumns, result.grandTotals),
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: fontSize + 0.8,
                        color: PdfColor.fromHex('#065F46'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          } else {
            widgets.add(
              _buildTable(
                rtlCols: rtlCols,
                columnWidths: columnWidths,
                rows: result.flatRows,
                totalsRow: result.grandTotals,
                totalsLabel: 'الإجمالي العام',
                fontSize: fontSize,
                fonts: fonts,
                isGrandTotalStyle: true,
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader({
    required String storeName,
    required String reportTitle,
    required String stamp,
    required String filterText,
    required int totalRowCount,
    required int visibleColCount,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColor.fromHex('#1E3A8A'), width: 1.5),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                reportTitle,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#0F172A'),
                ),
              ),
              pw.Text(
                '$storeName  •  $stamp',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: PdfColor.fromHex('#475569'),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  filterText,
                  maxLines: 1,
                  overflow: pw.TextOverflow.clip,
                  style: pw.TextStyle(
                    fontSize: 8,
                    color: PdfColor.fromHex('#475569'),
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Text(
                'الأسطر: $totalRowCount  •  الأعمدة: $visibleColCount',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#1E3A8A'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildFooter(pw.Context ctx) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 6),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColor.fromHex('#CBD5E1'), width: 0.6),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'نظام وتد لإدارة السوبر ماركت — تقرير مطبوع',
            style: pw.TextStyle(
              fontSize: 7.5,
              color: PdfColor.fromHex('#64748B'),
            ),
          ),
          pw.Text(
            'صفحة ${ctx.pageNumber} من ${ctx.pagesCount}',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#334155'),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Table _buildTable<T>({
    required List<WatadReportColumn<T>> rtlCols,
    required Map<int, pw.TableColumnWidth> columnWidths,
    required List<T> rows,
    required Map<String, double> totalsRow,
    required String totalsLabel,
    required double fontSize,
    required ({pw.Font base, pw.Font bold}) fonts,
    required bool isGrandTotalStyle,
  }) {
    final border = pw.TableBorder.all(
      color: PdfColor.fromHex('#CBD5E1'),
      width: 0.5,
    );

    final tableRows = <pw.TableRow>[
      // Repeating header row across pages
      pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('#1E3A8A'),
        ),
        children: [
          for (final col in rtlCols)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4.5,
              ),
              alignment: pw.Alignment.center,
              child: pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                child: pw.Text(
                  col.label,
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: fontSize,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ),
        ],
      ),

      // Data rows
      for (var i = 0; i < rows.length; i++)
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: i.isOdd ? PdfColor.fromHex('#F8FAFC') : PdfColors.white,
          ),
          children: [
            for (final col in rtlCols)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 3.5,
                ),
                alignment: col.isNumeric
                    ? pw.Alignment.centerLeft
                    : pw.Alignment.centerRight,
                child: col.isNumeric
                    ? pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Text(
                          col.stringValue(rows[i]),
                          style: pw.TextStyle(
                            font: fonts.base,
                            fontSize: fontSize,
                            color: PdfColor.fromHex('#0F172A'),
                          ),
                        ),
                      )
                    : pw.Text(
                        col.stringValue(rows[i]),
                        maxLines: 2,
                        style: pw.TextStyle(
                          font: fonts.base,
                          fontSize: fontSize,
                          color: PdfColor.fromHex('#0F172A'),
                        ),
                      ),
              ),
          ],
        ),
    ];

    // Totals row inside same Table so column widths stay 100% aligned
    if (rows.isNotEmpty) {
      final totalBg = isGrandTotalStyle
          ? PdfColor.fromHex('#D1FAE5')
          : PdfColor.fromHex('#EFF6FF');
      final totalFg = isGrandTotalStyle
          ? PdfColor.fromHex('#065F46')
          : PdfColor.fromHex('#1E3A8A');
      tableRows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: totalBg),
          children: [
            for (var i = 0; i < rtlCols.length; i++)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4.5,
                ),
                alignment: i == rtlCols.length - 1
                    ? pw.Alignment.centerRight
                    : pw.Alignment.centerLeft,
                child: i == rtlCols.length - 1
                    ? pw.Text(
                        totalsLabel,
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: fontSize,
                          color: totalFg,
                        ),
                      )
                    : (totalsRow.containsKey(rtlCols[i].id)
                        ? pw.FittedBox(
                            fit: pw.BoxFit.scaleDown,
                            alignment: pw.Alignment.centerLeft,
                            child: pw.Text(
                              rtlCols[i].formatTotal(totalsRow[rtlCols[i].id]!),
                              style: pw.TextStyle(
                                font: fonts.bold,
                                fontSize: fontSize,
                                color: totalFg,
                              ),
                            ),
                          )
                        : pw.SizedBox()),
              ),
          ],
        ),
      );
    }

    return pw.Table(
      border: border,
      columnWidths: columnWidths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: tableRows,
    );
  }

  static String _inlineTotalsText<T>(
    List<WatadReportColumn<T>> cols,
    Map<String, double> totals,
  ) {
    final parts = <String>[];
    for (final col in cols) {
      if (col.aggregation == WatadReportAggregation.sum &&
          totals.containsKey(col.id)) {
        parts.add('${col.label}: ${col.formatTotal(totals[col.id]!)}');
      }
    }
    return parts.take(4).join('  •  ');
  }

  static String _formatTimestamp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}
