import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../engine/watad_pdf_engine.dart';
import '../../models/print_models.dart';
import '../../providers/print_providers.dart';

/// Lightweight Visual Print Review Modal before dispatching to printer or PDF.
/// Includes an instant Style / Seasonal Theme / Sketch Switcher sidebar with
/// `150ms` debounced PDF raster regeneration + crisp fallback card preview.
class WatadPrintReviewDialog extends ConsumerStatefulWidget {
  const WatadPrintReviewDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const WatadPrintReviewDialog(),
    );
  }

  @override
  ConsumerState<WatadPrintReviewDialog> createState() =>
      _WatadPrintReviewDialogState();
}

class _WatadPrintReviewDialogState
    extends ConsumerState<WatadPrintReviewDialog> {
  final TextEditingController _bannerCtrl = TextEditingController();
  final TextEditingController _copiesCtrl = TextEditingController(text: '1');
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  Timer? _debounce;
  Uint8List? _pdfBytes;
  final Map<int, ui.Image> _rasterCache = {};
  int _pageCount = 1;
  int _currentPage = 0;
  bool _autoFit = true;
  double _zoom = 1.0;
  double _lastFitScale = 1.0;
  bool _generating = true;
  bool _rasterUnavailable = false;
  bool _controlsCollapsed = false;
  int _generationToken = 0;

  @override
  void initState() {
    super.initState();
    final state = ref.read(printQueueProvider);
    _bannerCtrl.text = state.options.customBannerTitle;
    _regeneratePdfImmediate();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _toast.dismiss();
    _bannerCtrl.dispose();
    _copiesCtrl.dispose();
    _clearRasterCache();
    super.dispose();
  }

  void _clearRasterCache() {
    for (final img in _rasterCache.values) {
      img.dispose();
    }
    _rasterCache.clear();
  }

  void _scheduleRegenerate() {
    _debounce?.cancel();
    setState(() => _generating = true);
    _debounce = Timer(const Duration(milliseconds: 150), _regeneratePdfImmediate);
  }

  Future<void> _regeneratePdfImmediate() async {
    final token = ++_generationToken;
    if (!mounted) return;
    setState(() => _generating = true);

    final state = ref.read(printQueueProvider);
    final estimate = state.batchEstimate;
    final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
      items: state.items,
      template: state.selectedTemplate,
      options: state.options,
    );
    if (!mounted || token != _generationToken) return;

    _clearRasterCache();
    final nextPages = math.max(1, estimate.estimatedPages);
    setState(() {
      _pdfBytes = bytes;
      _pageCount = nextPages;
      _currentPage = _currentPage.clamp(0, nextPages - 1);
      _generating = false;
      _rasterUnavailable = false;
    });

    await _rasterizePage(_currentPage, token);
  }

  Future<void> _rasterizePage(int pageIndex, int token) async {
    final bytes = _pdfBytes;
    if (bytes == null || _rasterCache.containsKey(pageIndex)) return;
    try {
      await for (final raster in Printing.raster(
        bytes,
        pages: [pageIndex],
        dpi: 130,
      )) {
        final image = await raster.toImage();
        if (!mounted || token != _generationToken) {
          image.dispose();
          return;
        }
        setState(() {
          _rasterCache[pageIndex]?.dispose();
          _rasterCache[pageIndex] = image;
        });
        break;
      }
    } catch (_) {
      if (!mounted || token != _generationToken) return;
      setState(() => _rasterUnavailable = true);
    }
  }

  Future<void> _goToPage(int page) async {
    final safe = page.clamp(0, math.max(0, _pageCount - 1)).toInt();
    if (safe == _currentPage) return;
    setState(() => _currentPage = safe);
    await _rasterizePage(safe, _generationToken);
  }

  Future<void> _printNow() async {
    final state = ref.read(printQueueProvider);
    final bytes = _pdfBytes ??
        await WatadPdfEngine.buildLabelsAndSignsPdf(
          items: state.items,
          template: state.selectedTemplate,
          options: state.options,
        );
    final prefs = ref.read(printerPreferencesProvider);
    final targetPrinter = prefs.printerForCategory(
      state.selectedTemplate.category,
    );

    final ok =
        await ref.read(printerPreferencesProvider.notifier).executeDirectPrint(
              pdfBytes: bytes,
              jobName: state.selectedTemplate.labelAr,
              preferredPrinterName: targetPrinter,
              category: state.selectedTemplate.category,
              entityCode: state.selectedTemplate.name,
            );
    if (!mounted) return;
    _toast.show(
      context,
      message: ok
          ? 'تم إرسال مهمة الطباعة (${state.selectedTemplate.labelAr})'
          : 'تعذر إرسال الطباعة أو تم إلغاؤها من نافذة النظام',
      tone: ok ? WatadToastTone.success : WatadToastTone.warning,
    );
  }

  Future<void> _savePdf() async {
    final state = ref.read(printQueueProvider);
    final bytes = _pdfBytes ??
        await WatadPdfEngine.buildLabelsAndSignsPdf(
          items: state.items,
          template: state.selectedTemplate,
          options: state.options,
        );
    final ok = await ref.read(printerPreferencesProvider.notifier).savePdfFile(
          pdfBytes: bytes,
          suggestedFileName: '${state.selectedTemplate.name}.pdf',
          entityCode: state.selectedTemplate.name,
        );
    if (!mounted) return;
    _toast.show(
      context,
      message: ok ? 'تم تجهيز وحفظ ملف PDF بنجاح' : 'تم إلغاء حفظ ملف PDF',
      tone: ok ? WatadToastTone.success : WatadToastTone.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final state = ref.watch(printQueueProvider);
    final notifier = ref.read(printQueueProvider.notifier);
    final prefs = ref.watch(printerPreferencesProvider);
    final targetPrinter =
        prefs.printerForCategory(state.selectedTemplate.category) ??
            'الافتراضي للنظام';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
          const SingleActivator(LogicalKeyboardKey.enter): _printNow,
        },
        child: Dialog(
          backgroundColor: colors.panel,
          elevation: 0,
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            side: BorderSide(color: colors.borderStrong),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 920;
              final maxW = math.min(1220.0, constraints.maxWidth);
              final maxH = math.min(840.0, constraints.maxHeight);

              return SizedBox(
                width: maxW,
                height: maxH,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Top Review Toolbar
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(bottom: BorderSide(color: colors.border)),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(spacing.borderRadius),
                        ),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Icon(
                                Icons.preview_outlined,
                                size: 18,
                                color: colors.indigo.primary,
                              ),
                              Text(
                                'مراجعة ومعاينة الطباعة',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Container(
                                height: 34,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  borderRadius: BorderRadius.circular(
                                    spacing.borderRadius,
                                  ),
                                  border: Border.all(color: colors.border),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<PrintTemplateType>(
                                    value: state.selectedTemplate,
                                    dropdownColor: colors.panel,
                                    elevation: 0,
                                    style: textTheme.bodySmall,
                                    items: [
                                      for (final t in PrintTemplateType.values)
                                        DropdownMenuItem(
                                          value: t,
                                          child: Text(
                                            t.labelAr,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: (t) {
                                      if (t == null) return;
                                      setState(() => _autoFit = true);
                                      notifier.setTemplate(t);
                                      _scheduleRegenerate();
                                    },
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.blue.tintBg,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: colors.blue.tintBorder,
                                  ),
                                ),
                                child: Text(
                                  targetPrinter,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.blue.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          Wrap(
                            spacing: 4,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 28,
                                height: 28,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  tooltip: 'الصفحة السابقة',
                                  onPressed: _currentPage > 0
                                      ? () => _goToPage(_currentPage - 1)
                                      : null,
                                  icon: const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                  ),
                                ),
                              ),
                              Text(
                                '${_currentPage + 1} / $_pageCount',
                                style: context.tabularStyle(
                                  textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 28,
                                height: 28,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  tooltip: 'الصفحة التالية',
                                  onPressed: _currentPage < _pageCount - 1
                                      ? () => _goToPage(_currentPage + 1)
                                      : null,
                                  icon: const Icon(
                                    Icons.chevron_left_rounded,
                                    size: 18,
                                  ),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 18,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                color: colors.border,
                              ),
                              SizedBox(
                                width: 28,
                                height: 28,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  tooltip: 'تصغير',
                                  onPressed: () => setState(() {
                                    final base = _autoFit ? _lastFitScale : _zoom;
                                    _autoFit = false;
                                    _zoom = (base - 0.15).clamp(0.35, 3.6);
                                  }),
                                  icon: const Icon(Icons.zoom_out, size: 17),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Text(
                                  _autoFit
                                      ? 'ملاءمة تلقائية'
                                      : '${(_zoom * 100).round()}%',
                                  style: context.tabularStyle(
                                    textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 28,
                                height: 28,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  tooltip: 'تكبير',
                                  onPressed: () => setState(() {
                                    final base = _autoFit ? _lastFitScale : _zoom;
                                    _autoFit = false;
                                    _zoom = (base + 0.15).clamp(0.35, 3.6);
                                  }),
                                  icon: const Icon(Icons.zoom_in, size: 17),
                                ),
                              ),
                              SizedBox(
                                height: 28,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    backgroundColor: _autoFit
                                        ? colors.accentSubtle
                                        : Colors.transparent,
                                  ),
                                  onPressed: () =>
                                      setState(() => _autoFit = true),
                                  child: Text(
                                    'ملاءمة',
                                    style: TextStyle(
                                      fontWeight: _autoFit
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: 28,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                    ),
                                  ),
                                  onPressed: () => setState(() {
                                    _autoFit = false;
                                    _zoom = 1.0;
                                  }),
                                  child: const Text('100%'),
                                ),
                              ),
                              if (narrow)
                                SizedBox(
                                  height: 30,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: () => setState(
                                      () => _controlsCollapsed =
                                          !_controlsCollapsed,
                                    ),
                                    icon: const Icon(Icons.tune, size: 14),
                                    label: Text(
                                      _controlsCollapsed ? 'خيارات' : 'إخفاء',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (_generating) const LinearProgressIndicator(minHeight: 2),

                    // 2. Center Preview Stage + Side Options & Style Switcher
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: RepaintBoundary(
                              child: Container(
                                color: colors.canvas,
                                child: LayoutBuilder(
                                  builder: (_, stageCons) {
                                    final tpl = state.selectedTemplate;
                                    final rasterImg =
                                        _rasterCache[_currentPage];
                                    final usingRaster =
                                        rasterImg != null && !_rasterUnavailable;
                                    final baseW = usingRaster
                                        ? tpl.widthMm * (72.0 / 25.4)
                                        : (tpl.isThermalRoll ? 220.0 : 520.0);
                                    final baseH = baseW *
                                        (tpl.heightMm / tpl.widthMm);
                                    final availW = math.max(
                                      120.0,
                                      stageCons.maxWidth - 36,
                                    );
                                    final availH = math.max(
                                      120.0,
                                      stageCons.maxHeight - 36,
                                    );
                                    final fitScale = math
                                        .min(availW / baseW, availH / baseH)
                                        .clamp(0.35, 3.6);
                                    _lastFitScale = fitScale;
                                    final activeScale =
                                        _autoFit ? fitScale : _zoom;

                                    return InteractiveViewer(
                                      minScale: 0.5,
                                      maxScale: 2.5,
                                      child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(18),
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                              minWidth: availW,
                                              minHeight: availH,
                                            ),
                                            child: Center(
                                              child: SizedBox(
                                                key: const Key(
                                                  'print_review_preview_box',
                                                ),
                                                width: baseW * activeScale,
                                                height: baseH * activeScale,
                                                child: FittedBox(
                                                  fit: BoxFit.contain,
                                                  child: SizedBox(
                                                    width: baseW,
                                                    height: baseH,
                                                    child: _buildPreviewSurface(
                                                      state: state,
                                                      colors: colors,
                                                      textTheme: textTheme,
                                                      cardW: baseW,
                                                      cardH: baseH,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),

                          if (!narrow || !_controlsCollapsed) ...[
                            Container(width: 1, color: colors.border),
                            SizedBox(
                              width: narrow ? 250 : 315,
                              child: _buildSideTogglesPanel(
                                state: state,
                                notifier: notifier,
                                colors: colors,
                                textTheme: textTheme,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // 3. Footer
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(top: BorderSide(color: colors.border)),
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(spacing.borderRadius),
                        ),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'إجمالي الملصقات: ${state.totalCopies}  •  الأوراق التقديرية: ${state.batchEstimate.estimatedPages}',
                            style: context.tabularStyle(
                              textTheme.labelMedium?.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('إغلاق (Esc)'),
                              ),
                              OutlinedButton.icon(
                                onPressed: state.items.isEmpty ? null : _savePdf,
                                icon: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 16,
                                ),
                                label: const Text('حفظ PDF'),
                              ),
                              FilledButton.icon(
                                onPressed:
                                    state.items.isEmpty ? null : _printNow,
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.emerald.primary,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.print_rounded, size: 16),
                                label: const Text('طباعة الآن (Enter)'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewSurface({
    required PrintQueueState state,
    required WatadColors colors,
    required TextTheme textTheme,
    required double cardW,
    required double cardH,
  }) {
    final rasterImg = _rasterCache[_currentPage];
    if (rasterImg != null && !_rasterUnavailable) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: colors.borderStrong),
        ),
        child: RawImage(
          image: rasterImg,
          fit: BoxFit.contain,
        ),
      );
    }

    // Deterministic lightweight fallback honoring colorTheme, designStyle & sketch
    final tpl = state.selectedTemplate;
    final opts = state.options;
    final pal = opts.colorTheme;
    final primary = Color(pal.primaryInt);
    final accent = Color(pal.accentInt);
    final tintBg = Color(pal.tintSurfaceInt);

    final expanded = <PrintQueueItem>[
      for (final item in state.items)
        for (var i = 0; i < math.max(1, item.copies); i++) item,
    ];
    final perPage = math.max(1, tpl.labelsPerSheet);
    final start = _currentPage * perPage;
    final slice = start < expanded.length
        ? expanded.sublist(start, math.min(start + perPage, expanded.length))
        : const <PrintQueueItem>[];

    return Container(
      width: cardW,
      height: cardH,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: colors.borderStrong),
      ),
      child: slice.isEmpty
          ? Center(
              child: Text(
                'لا توجد أصناف للمعاينة',
                style: textTheme.bodyMedium?.copyWith(color: Colors.black54),
              ),
            )
          : DefaultTextStyle(
              style: const TextStyle(color: Color(0xFF0F172A)),
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: tpl.columns,
                  childAspectRatio: (tpl.widthMm / tpl.columns) /
                      (tpl.heightMm / tpl.rows),
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                ),
                itemCount: slice.length,
                itemBuilder: (_, idx) {
                  final item = slice[idx];
                  return Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: item.hasPromo ? tintBg : Colors.white,
                      border: opts.showCutLines
                          ? Border.all(color: primary.withValues(alpha: 0.45))
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (opts.showStoreHeader)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1.5,
                            ),
                            color: primary,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    item.hasPromo
                                        ? opts.customBannerTitle
                                        : opts.storeDisplayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(pal.inkOnPrimaryInt),
                                    ),
                                  ),
                                ),
                                if (item.hasPromo && opts.showSavingsBadge)
                                  Text(
                                    '-${item.savingsPercent.toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontSize: 8,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        Text(
                          item.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (item.hasPromo &&
                                  opts.showOldPriceStrikethrough) ...[
                                Text(
                                  WatadProduct.formatNumber(item.regularPrice),
                                  style: const TextStyle(
                                    fontSize: 8.5,
                                    color: Colors.black45,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                '${WatadProduct.formatNumber(item.effectivePrice)} ج.م',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (opts.showBarcode)
                          Text(
                            item.barcode,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 8,
                              color: Colors.black54,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _buildSideTogglesPanel({
    required PrintQueueState state,
    required PrintQueueNotifier notifier,
    required WatadColors colors,
    required TextTheme textTheme,
  }) {
    final opts = state.options;
    final compatStyles =
        PrintDesignStyle.stylesForTemplate(state.selectedTemplate);
    final selectedStyle = PrintDesignStyle.compatibleForTemplate(
      opts.designStyle,
      state.selectedTemplate,
    );

    void setOpts(PrintTemplateOptions next) {
      notifier.updateOptions(next);
      _scheduleRegenerate();
    }

    return Container(
      color: colors.surface,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ثيمات موسمية سريعة',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final preset in PrintStylePresets.all)
                  InkWell(
                    onTap: () {
                      notifier.applyStylePreset(preset);
                      _bannerCtrl.text = preset.customBannerTitle;
                      _scheduleRegenerate();
                    },
                    splashFactory: NoSplash.splashFactory,
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: opts.colorTheme == preset.colorTheme
                            ? Color(preset.colorTheme.tintSurfaceInt)
                            : colors.panel,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: opts.colorTheme == preset.colorTheme
                              ? Color(preset.colorTheme.primaryInt)
                              : colors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Color(preset.colorTheme.primaryInt),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            preset.labelAr,
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            WatadDropdownField<PrintDesignStyle>(
              label: 'تخطيط وشكل التصميم',
              value: selectedStyle,
              items: [
                for (final s in compatStyles)
                  DropdownMenuItem(
                    value: s,
                    child: Text(
                      s.labelAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (s) {
                if (s != null) setOpts(opts.copyWith(designStyle: s));
              },
            ),
            const SizedBox(height: 10),
            Text(
              'ألوان التصميم',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final theme in PrintColorTheme.values)
                  Tooltip(
                    message: theme.labelAr,
                    child: InkWell(
                      onTap: () => setOpts(opts.copyWith(colorTheme: theme)),
                      splashFactory: NoSplash.splashFactory,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Color(theme.primaryInt),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: opts.colorTheme == theme
                                ? Color(theme.accentInt)
                                : colors.border,
                            width: opts.colorTheme == theme ? 2.5 : 1,
                          ),
                        ),
                        child: opts.colorTheme == theme
                            ? Icon(
                                Icons.check,
                                size: 13,
                                color: Color(theme.inkOnPrimaryInt),
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            WatadDropdownField<PrintSketchPattern>(
              label: 'رسومات السكيتش بالخلفية',
              value: opts.sketchPattern,
              items: [
                for (final p in PrintSketchPattern.values)
                  DropdownMenuItem(
                    value: p,
                    child: Text(
                      p.labelAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (p) {
                if (p != null) setOpts(opts.copyWith(sketchPattern: p));
              },
            ),
            const SizedBox(height: 6),
            WatadToggleRow(
              label: 'إظهار رسومات الخلفية',
              useSwitch: true,
              value: opts.showBackgroundSketches,
              onChanged: (v) =>
                  setOpts(opts.copyWith(showBackgroundSketches: v)),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0;
                    i < PrintSketchIntensity.values.length;
                    i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: InkWell(
                      onTap: () => setOpts(
                        opts.copyWith(
                          sketchIntensity: PrintSketchIntensity.values[i],
                        ),
                      ),
                      splashFactory: NoSplash.splashFactory,
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                          color: opts.sketchIntensity ==
                                  PrintSketchIntensity.values[i]
                              ? colors.indigo.tintBg
                              : colors.panel,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: opts.sketchIntensity ==
                                    PrintSketchIntensity.values[i]
                                ? colors.indigo.primary
                                : colors.border,
                          ),
                        ),
                        child: Text(
                          PrintSketchIntensity.values[i].labelAr
                              .split('(')
                              .first
                              .trim(),
                          textAlign: TextAlign.center,
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Divider(color: colors.border),
            const SizedBox(height: 8),
            WatadTextField(
              label: 'عنوان العرض / البانر',
              controller: _bannerCtrl,
              hintText: 'عرض خاص',
              onChanged: (v) => setOpts(
                opts.copyWith(customBannerTitle: v.trim().isEmpty ? 'عرض خاص' : v),
              ),
            ),
            const SizedBox(height: 10),
            WatadToggleRow(
              label: 'السعر القديم مشطوب',
              useSwitch: true,
              value: opts.showOldPriceStrikethrough,
              onChanged: (v) =>
                  setOpts(opts.copyWith(showOldPriceStrikethrough: v)),
            ),
            const SizedBox(height: 6),
            WatadToggleRow(
              label: 'شارة التوفير (%)',
              useSwitch: true,
              value: opts.showSavingsBadge,
              onChanged: (v) => setOpts(opts.copyWith(showSavingsBadge: v)),
            ),
            const SizedBox(height: 6),
            WatadToggleRow(
              label: 'تاريخ انتهاء العرض',
              useSwitch: true,
              value: opts.showExpiryDate,
              onChanged: (v) => setOpts(opts.copyWith(showExpiryDate: v)),
            ),
            const SizedBox(height: 6),
            WatadToggleRow(
              label: 'عرض الباركود',
              useSwitch: true,
              value: opts.showBarcode,
              onChanged: (v) => setOpts(opts.copyWith(showBarcode: v)),
            ),
            const SizedBox(height: 6),
            WatadToggleRow(
              label: 'اسم المكان / الشعار',
              useSwitch: true,
              value: opts.showStoreHeader,
              onChanged: (v) => setOpts(opts.copyWith(showStoreHeader: v)),
            ),
            const SizedBox(height: 6),
            WatadToggleRow(
              label: 'خطوط القص (A4)',
              useSwitch: true,
              value: opts.showCutLines,
              onChanged: (v) => setOpts(opts.copyWith(showCutLines: v)),
            ),
            const SizedBox(height: 12),
            Divider(color: colors.border),
            const SizedBox(height: 10),
            WatadLabeledField(
              label: 'توحيد عدد النسخ لجميع الأصناف',
              child: Row(
                children: [
                  Expanded(
                    child: WatadTextField(
                      controller: _copiesCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textStyle: context.tabularStyle(textTheme.bodySmall),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final n = int.tryParse(_copiesCtrl.text.trim()) ?? 1;
                      notifier.setAllCopies(math.max(1, n));
                      _scheduleRegenerate();
                    },
                    child: const Text('تطبيق'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
