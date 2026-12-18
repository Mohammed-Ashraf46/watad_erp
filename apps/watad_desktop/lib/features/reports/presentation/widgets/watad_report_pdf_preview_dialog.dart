import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../printing/models/print_models.dart';
import '../../../printing/providers/print_providers.dart';
import '../../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../engine/watad_report_engine.dart';
import '../../engine/watad_report_pdf_exporter.dart';
import '../../models/watad_report_column.dart';

/// Auto-Fit PDF Print Preview & Direct Windows Print dialog for tabular reports.
class WatadReportPdfPreviewDialog<T> extends ConsumerStatefulWidget {
  const WatadReportPdfPreviewDialog({
    super.key,
    required this.reportTitle,
    required this.storeName,
    required this.activeFiltersSummary,
    required this.visibleColumns,
    required this.result,
    required this.entityCode,
  });

  final String reportTitle;
  final String storeName;
  final Map<String, String> activeFiltersSummary;
  final List<WatadReportColumn<T>> visibleColumns;
  final WatadReportResult<T> result;
  final String entityCode;

  static Future<void> show<T>(
    BuildContext context, {
    required String reportTitle,
    required String storeName,
    required Map<String, String> activeFiltersSummary,
    required List<WatadReportColumn<T>> visibleColumns,
    required WatadReportResult<T> result,
    required String entityCode,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => WatadReportPdfPreviewDialog<T>(
        reportTitle: reportTitle,
        storeName: storeName,
        activeFiltersSummary: activeFiltersSummary,
        visibleColumns: visibleColumns,
        result: result,
        entityCode: entityCode,
      ),
    );
  }

  @override
  ConsumerState<WatadReportPdfPreviewDialog<T>> createState() =>
      _WatadReportPdfPreviewDialogState<T>();
}

class _WatadReportPdfPreviewDialogState<T>
    extends ConsumerState<WatadReportPdfPreviewDialog<T>> {
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  final Map<int, ui.Image> _rasterCache = {};
  Uint8List? _pdfBytes;
  int _pageCount = 1;
  int _currentPage = 0;
  bool _generating = true;
  bool _rasterUnavailable = false;
  bool _autoFit = true;
  double _zoom = 1.0;

  @override
  void initState() {
    super.initState();
    _buildPdf();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _toast.dismiss();
    for (final img in _rasterCache.values) {
      img.dispose();
    }
    _rasterCache.clear();
    super.dispose();
  }

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _printNow();
      return true;
    }
    return false;
  }

  Future<void> _buildPdf() async {
    final bytes = await WatadReportPdfExporter.buildPdfBytes<T>(
      reportTitle: widget.reportTitle,
      activeFiltersSummary: widget.activeFiltersSummary,
      visibleColumns: widget.visibleColumns,
      result: widget.result,
      storeName: widget.storeName,
    );
    if (!mounted) return;
    setState(() {
      _pdfBytes = bytes;
      _generating = false;
    });
    await _rasterizePage(0);
  }

  Future<void> _rasterizePage(int page) async {
    final bytes = _pdfBytes;
    if (bytes == null) return;
    try {
      var pagesSeen = 0;
      await for (final raster in Printing.raster(bytes, dpi: 120)) {
        final image = await raster.toImage();
        if (!mounted) {
          image.dispose();
          return;
        }
        _rasterCache[pagesSeen]?.dispose();
        _rasterCache[pagesSeen] = image;
        pagesSeen++;
      }
      if (!mounted) return;
      setState(() {
        _pageCount = math.max(1, pagesSeen);
        _currentPage = page.clamp(0, _pageCount - 1);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _rasterUnavailable = true);
    }
  }

  Future<void> _printNow() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;
    final prefs = ref.read(printerPreferencesProvider);
    final ok =
        await ref.read(printerPreferencesProvider.notifier).executeDirectPrint(
              pdfBytes: bytes,
              jobName: widget.reportTitle,
              preferredPrinterName: prefs.a4LaserPrinterName,
              category: PrintPrinterCategory.a4Laser,
              entityCode: widget.entityCode,
            );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.reports,
          action: AuditAction.exported,
          severity: AuditSeverity.info,
          entityType: 'report_pdf_print',
          entityId: 'rprt_${DateTime.now().microsecondsSinceEpoch}',
          entityCode: widget.entityCode,
          entityTitle: widget.reportTitle,
          summaryAr:
              'طباعة PDF لتقرير "${widget.reportTitle}" (${widget.visibleColumns.length} عمود • ${widget.result.totalRowCount} سطر)',
        );
    if (!mounted) return;
    _toast.show(
      context,
      message: ok
          ? 'تم إرسال التقرير إلى طابعة A4 بنجاح'
          : 'تم فتح حوار طباعة النظام للتقرير',
      tone: WatadToastTone.info,
    );
  }

  Future<void> _savePdf() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;
    final now = DateTime.now();
    final name =
        'Watad_Report_${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.pdf';
    await ref.read(printerPreferencesProvider.notifier).savePdfFile(
          pdfBytes: bytes,
          suggestedFileName: name,
          entityCode: widget.entityCode,
        );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.reports,
          action: AuditAction.exported,
          severity: AuditSeverity.info,
          entityType: 'report_pdf_save',
          entityId: 'rpdf_${DateTime.now().microsecondsSinceEpoch}',
          entityCode: widget.entityCode,
          entityTitle: widget.reportTitle,
          summaryAr:
              'حفظ ملف PDF لتقرير "${widget.reportTitle}" (${widget.visibleColumns.length} عمود)',
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final pageFormat =
        WatadReportPdfExporter.resolvePageFormat(widget.visibleColumns);
    final isLandscape = pageFormat.width > pageFormat.height;
    final targetPrinter = ref.watch(printerPreferencesProvider).a4LaserPrinterName;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080, maxHeight: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Toolbar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(bottom: BorderSide(color: colors.border)),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(10)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 18,
                          color: colors.indigo.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'معاينة طباعة: ${widget.reportTitle}',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.blue.tintBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: colors.blue.tintBorder),
                          ),
                          child: Text(
                            isLandscape
                                ? 'A4 عرضي (${widget.visibleColumns.length} عمود)'
                                : 'A4 طولي (${widget.visibleColumns.length} عمود)',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.blue.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_pageCount > 1) ...[
                          IconButton(
                            onPressed: _currentPage > 0
                                ? () =>
                                    setState(() => _currentPage--)
                                : null,
                            icon: const Icon(Icons.chevron_right, size: 18),
                          ),
                          Text(
                            '${_currentPage + 1} / $_pageCount',
                            style: context.tabularStyle(textTheme.labelSmall),
                          ),
                          IconButton(
                            onPressed: _currentPage < _pageCount - 1
                                ? () =>
                                    setState(() => _currentPage++)
                                : null,
                            icon: const Icon(Icons.chevron_left, size: 18),
                          ),
                        ],
                        OutlinedButton(
                          onPressed: () => setState(() => _autoFit = true),
                          child: const Text('ملاءمة تلقائية'),
                        ),
                        IconButton(
                          onPressed: () => setState(() {
                            _autoFit = false;
                            _zoom = (_zoom - 0.15).clamp(0.4, 2.5);
                          }),
                          icon: const Icon(Icons.zoom_out, size: 17),
                        ),
                        IconButton(
                          onPressed: () => setState(() {
                            _autoFit = false;
                            _zoom = (_zoom + 0.15).clamp(0.4, 2.5);
                          }),
                          icon: const Icon(Icons.zoom_in, size: 17),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Preview Canvas
              Expanded(
                child: Container(
                  color: colors.canvas,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  child: _generating
                      ? const CircularProgressIndicator()
                      : (_rasterCache[_currentPage] != null &&
                              !_rasterUnavailable)
                          ? LayoutBuilder(
                              builder: (_, cons) {
                                final img = _rasterCache[_currentPage]!;
                                final aspect = img.width / img.height;
                                final fitW = math.min(
                                  cons.maxWidth - 20,
                                  (cons.maxHeight - 20) * aspect,
                                );
                                final targetW = _autoFit
                                    ? fitW
                                    : (img.width * 0.75 * _zoom);
                                return InteractiveViewer(
                                  child: Container(
                                    width: math.max(160.0, targetW),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: RawImage(
                                      image: img,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                );
                              },
                            )
                          : _FallbackReportSummaryCard(
                              reportTitle: widget.reportTitle,
                              storeName: widget.storeName,
                              pageFormat: pageFormat,
                              visibleColCount: widget.visibleColumns.length,
                              rowCount: widget.result.totalRowCount,
                            ),
                ),
              ),

              // Bottom Action Strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(top: BorderSide(color: colors.border)),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(10)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      targetPrinter == null
                          ? 'طابعة A4: الافتراضية للنظام'
                          : 'طابعة A4: $targetPrinter',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('إغلاق (Esc)'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _pdfBytes == null ? null : _savePdf,
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('حفظ PDF'),
                        ),
                        FilledButton.icon(
                          onPressed: _pdfBytes == null ? null : _printNow,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.indigo.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: const Text('طباعة الآن (Enter)'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackReportSummaryCard extends StatelessWidget {
  const _FallbackReportSummaryCard({
    required this.reportTitle,
    required this.storeName,
    required this.pageFormat,
    required this.visibleColCount,
    required this.rowCount,
  });

  final String reportTitle;
  final String storeName;
  final PdfPageFormat pageFormat;
  final int visibleColCount;
  final int rowCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final isLandscape = pageFormat.width > pageFormat.height;
    return Container(
      width: 460,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.picture_as_pdf_outlined,
            size: 36,
            color: colors.indigo.primary,
          ),
          const SizedBox(height: 10),
          Text(
            reportTitle,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '$storeName  •  ${isLandscape ? 'A4 Landscape' : 'A4 Portrait'}',
            style: context.tabularStyle(
              Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                  ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'جاهز للطباعة والحفظ: $visibleColCount عمود • $rowCount سطر',
            style: context.tabularStyle(Theme.of(context).textTheme.labelMedium),
          ),
        ],
      ),
    );
  }
}
