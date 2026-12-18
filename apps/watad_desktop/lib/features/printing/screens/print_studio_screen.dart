import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';
import '../engine/watad_pdf_engine.dart';
import '../models/print_models.dart';
import '../providers/print_providers.dart';
import '../utils/print_rapid_entry_parser.dart';
import '../presentation/widgets/print_bulk_import_dialog.dart';
import '../presentation/widgets/print_style_thumbnail_card.dart';
import '../presentation/widgets/printer_preferences_dialog.dart';
import '../presentation/widgets/watad_print_review_dialog.dart';

enum _StudioPanelTab {
  size('المقاس'),
  style('الشكل والقالب'),
  themeSketch('الألوان والسكيتش');

  const _StudioPanelTab(this.labelAr);
  final String labelAr;
}

/// Full-bleed Unified Print & Signage Studio (`مركز الطباعة والتيكت`)
/// with Purchase-Invoice-grade rapid `F2` entry, `F4` bulk group import,
/// Undo/Redo, multi-layout templates, seasonal themes, and vector sketch options.
class PrintStudioScreen extends ConsumerStatefulWidget {
  const PrintStudioScreen({super.key});

  @override
  ConsumerState<PrintStudioScreen> createState() => _PrintStudioScreenState();
}

class _PrintStudioScreenState extends ConsumerState<PrintStudioScreen> {
  static const Object _omniboxTapGroup = Object();

  final TextEditingController _omniboxCtrl = TextEditingController();
  final FocusNode _omniboxFocus = FocusNode();
  final LayerLink _omniboxLayerLink = LayerLink();
  final TextEditingController _defaultCopiesCtrl =
      TextEditingController(text: '1');
  final TextEditingController _bulkCopiesCtrl =
      TextEditingController(text: '1');
  final ScrollController _gridHScroll = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  final Map<String, TextEditingController> _copyControllers = {};
  final Map<String, FocusNode> _copyFocusNodes = {};
  OverlayEntry? _omniboxOverlay;
  List<WatadProduct> _omniboxSuggestions = const [];
  int _omniboxHighlight = 0;
  _StudioPanelTab _panelTab = _StudioPanelTab.size;

  String? _flashedItemId;
  Timer? _flashTimer;
  bool _modalOpen = false;

  ProductFastIndex? _fastIndex;
  List<WatadProduct>? _indexedProducts;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _omniboxFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _flashTimer?.cancel();
    _removeOmniboxOverlay();
    _toast.dismiss();
    _omniboxCtrl.dispose();
    _omniboxFocus.dispose();
    _defaultCopiesCtrl.dispose();
    _bulkCopiesCtrl.dispose();
    _gridHScroll.dispose();
    for (final c in _copyControllers.values) {
      c.dispose();
    }
    for (final f in _copyFocusNodes.values) {
      f.dispose();
    }
    super.dispose();
  }

  ProductFastIndex _ensureFastIndex(List<WatadProduct> products) {
    if (_fastIndex == null || !identical(_indexedProducts, products)) {
      _indexedProducts = products;
      _fastIndex = ProductFastIndex.fromProducts(products);
    }
    return _fastIndex!;
  }

  int get _defaultQuickCopies =>
      math.max(1, int.tryParse(_defaultCopiesCtrl.text.trim()) ?? 1);

  void _focusOmnibox() {
    if (!mounted) return;
    _omniboxFocus.requestFocus();
    _omniboxCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _omniboxCtrl.text.length,
    );
  }

  void _triggerRowFlash(String itemId) {
    _flashTimer?.cancel();
    setState(() => _flashedItemId = itemId);
    _flashTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted) {
        setState(() => _flashedItemId = null);
      }
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted || _modalOpen) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final notifier = ref.read(printQueueProvider.notifier);

    if (key == LogicalKeyboardKey.f2) {
      _focusOmnibox();
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      _openAdvancedSearch();
      return true;
    }
    if (key == LogicalKeyboardKey.f4) {
      _openBulkGroupImport();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyP) {
      _openPrintReview();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyZ) {
      if (notifier.undo()) {
        _toast.show(
          context,
          message: 'تم التراجع عن آخر تعديل في قائمة الطباعة',
          tone: WatadToastTone.info,
        );
      }
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyY) {
      if (notifier.redo()) {
        _toast.show(
          context,
          message: 'تمت إعادة التعديل',
          tone: WatadToastTone.info,
        );
      }
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.delete) {
      notifier.removeSelectedItem();
      return true;
    }
    if (key == LogicalKeyboardKey.escape && _omniboxOverlay != null) {
      _removeOmniboxOverlay();
      return true;
    }

    // Queue grid row navigation & quick +/- copies when omnibox is empty
    final copyFocused = _copyFocusNodes.values.any((f) => f.hasFocus);
    if (!copyFocused && _omniboxOverlay == null) {
      if (key == LogicalKeyboardKey.arrowDown) {
        notifier.selectNextItem();
        return true;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        notifier.selectPreviousItem();
        return true;
      }
      if (_omniboxCtrl.text.trim().isEmpty) {
        if (key == LogicalKeyboardKey.numpadAdd ||
            key == LogicalKeyboardKey.add) {
          notifier.incrementSelectedCopies(1);
          return true;
        }
        if (key == LogicalKeyboardKey.numpadSubtract ||
            key == LogicalKeyboardKey.minus) {
          notifier.incrementSelectedCopies(-1);
          return true;
        }
      }
    }

    return false;
  }

  void _addProductToQueue(
    WatadProduct product, {
    int? copies,
    String sourceTag = 'يدوي',
  }) {
    final activeOffers = ref.read(activeProductOffersProvider);
    final qty = math.max(1, copies ?? _defaultQuickCopies);
    final item = ref.read(printQueueProvider.notifier).addProduct(
          product,
          activeOffer: activeOffers[product.id],
          copies: qty,
          sourceTag: sourceTag,
        );
    _triggerRowFlash(item.id);
    _toast.show(
      context,
      message: 'تمت إضافة "${product.nameAr}" ($qty نسخة)',
      tone: WatadToastTone.success,
    );
  }

  List<WatadProduct> _findSuggestions(
    String rawQuery,
    List<WatadProduct> products,
  ) {
    final parsed = PrintRapidEntryParser.parse(
      rawQuery,
      defaultCopies: _defaultQuickCopies,
    );
    final q = parsed.lookupQuery.trim().toLowerCase();
    if (q.length < 2) return const [];

    final index = _ensureFastIndex(products);
    final exact = index.lookupExact(q);
    if (exact != null) return [exact.product];

    if (RegExp(r'^\d+$').hasMatch(q)) {
      final matches = <WatadProduct>[];
      for (final p in products) {
        if (!p.isActive) continue;
        final codeMatch = p.itemCode.toLowerCase().contains(q);
        final barMatch = p.units.any(
          (u) => u.barcodes.any((b) => b.barcode.toLowerCase().contains(q)),
        );
        if (codeMatch || barMatch) {
          matches.add(p);
          if (matches.length >= 8) break;
        }
      }
      return matches;
    }

    return index.searchByName(q, limit: 8);
  }

  void _onOmniboxChanged(String q, List<WatadProduct> products) {
    final matches = _findSuggestions(q, products);
    setState(() {
      _omniboxSuggestions = matches;
      _omniboxHighlight = 0;
    });
    if (matches.isNotEmpty) {
      _showOmniboxOverlay();
    } else {
      _removeOmniboxOverlay();
    }
  }

  void _submitOmnibox(String q, List<WatadProduct> products) {
    final parsed = PrintRapidEntryParser.parse(
      q,
      defaultCopies: _defaultQuickCopies,
    );
    if (parsed.lookupQuery.isEmpty) return;

    final index = _ensureFastIndex(products);
    final exact = index.lookupExact(parsed.lookupQuery);
    WatadProduct? picked = exact?.product;

    if (picked == null && _omniboxSuggestions.isNotEmpty) {
      picked = _omniboxSuggestions[
          _omniboxHighlight.clamp(0, _omniboxSuggestions.length - 1)];
    }

    if (picked == null) {
      _toast.show(
        context,
        message: 'لم يتم العثور على صنف مطابق لـ "${parsed.lookupQuery}"',
        tone: WatadToastTone.warning,
      );
      _focusOmnibox();
      return;
    }

    _omniboxCtrl.clear();
    setState(() => _omniboxSuggestions = const []);
    _removeOmniboxOverlay();
    _addProductToQueue(picked, copies: parsed.copies);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusOmnibox());
  }

  void _pickAutocompleteSuggestion(WatadProduct p) {
    final parsed = PrintRapidEntryParser.parse(
      _omniboxCtrl.text,
      defaultCopies: _defaultQuickCopies,
    );
    _omniboxCtrl.clear();
    setState(() => _omniboxSuggestions = const []);
    _removeOmniboxOverlay();
    _addProductToQueue(p, copies: parsed.copies);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusOmnibox());
  }

  void _removeOmniboxOverlay() {
    _omniboxOverlay?.remove();
    _omniboxOverlay = null;
  }

  void _showOmniboxOverlay() {
    if (!mounted) return;
    if (_omniboxOverlay != null) {
      _omniboxOverlay!.markNeedsBuild();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _omniboxOverlay = OverlayEntry(
      builder: (_) {
        if (!mounted || _omniboxSuggestions.isEmpty) {
          return const SizedBox.shrink();
        }
        final colors = context.watadColors;
        final textTheme = Theme.of(context).textTheme;
        final safeIdx =
            _omniboxHighlight.clamp(0, _omniboxSuggestions.length - 1);
        final activeOffers = ref.read(activeProductOffersProvider);

        return Positioned.fill(
          child: CompositedTransformFollower(
            link: _omniboxLayerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 4),
            child: Align(
              alignment: Alignment.topRight,
              child: TapRegion(
                groupId: _omniboxTapGroup,
                onTapOutside: (_) => _removeOmniboxOverlay(),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Material(
                    elevation: 0,
                    color: colors.panel,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: BorderSide(color: colors.borderStrong),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 480,
                        maxHeight: 270,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: _omniboxSuggestions.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: colors.border),
                        itemBuilder: (_, idx) {
                          final p = _omniboxSuggestions[idx];
                          final offer = activeOffers[p.id];
                          final highlighted = idx == safeIdx;
                          return Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (_) => _pickAutocompleteSuggestion(p),
                            child: InkWell(
                              onTap: () => _pickAutocompleteSuggestion(p),
                              splashFactory: NoSplash.splashFactory,
                              child: Container(
                                color: highlighted ? colors.indigo.tintBg : null,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.surface,
                                        borderRadius: BorderRadius.circular(4),
                                        border:
                                            Border.all(color: colors.border),
                                      ),
                                      child: Text(
                                        p.itemCode,
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        p.nameAr,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (offer != null) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.emerald.tintBg,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border: Border.all(
                                            color: colors.emerald.tintBorder,
                                          ),
                                        ),
                                        child: Text(
                                          'عرض نشط',
                                          style: textTheme.labelSmall?.copyWith(
                                            fontSize: 10,
                                            color: colors.emerald.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Text(
                                      '${WatadProduct.formatNumber(offer?.promoPrice ?? p.baseUnit.salePrice)} ج.م',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: offer != null
                                              ? colors.emerald.primary
                                              : colors.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_omniboxOverlay!);
  }

  Future<void> _openAdvancedSearch() async {
    _removeOmniboxOverlay();
    _modalOpen = true;
    final picked = await showDialog<WatadProduct>(
      context: context,
      builder: (_) => const ProductAdvancedSearchDialog(warehouseId: 'wh_1'),
    );
    _modalOpen = false;
    if (picked != null && mounted) {
      _addProductToQueue(picked, copies: _defaultQuickCopies);
    }
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusOmnibox());
    }
  }

  Future<void> _openBulkGroupImport() async {
    _removeOmniboxOverlay();
    _modalOpen = true;
    final res = await PrintBulkImportDialog.show(context);
    _modalOpen = false;
    if (res != null && res.products.isNotEmpty && mounted) {
      final activeOffers = ref.read(activeProductOffersProvider);
      final count = ref.read(printQueueProvider.notifier).addProductsBatch(
            res.products,
            activeOffers,
            copies: res.copies,
          );
      _toast.show(
        context,
        message: 'تم استيراد $count صنف (${res.copies} نسخة لكل صنف)',
        tone: WatadToastTone.success,
      );
    }
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusOmnibox());
    }
  }

  Future<void> _openPrinterPrefs() async {
    _modalOpen = true;
    await showDialog<bool>(
      context: context,
      builder: (_) => const PrinterPreferencesDialog(),
    );
    _modalOpen = false;
  }

  Future<void> _openPrintReview() async {
    final state = ref.read(printQueueProvider);
    if (state.items.isEmpty) {
      _toast.show(
        context,
        message: 'قائمة الطباعة فارغة — أضف صنفاً واحداً على الأقل للمعاينة.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    _modalOpen = true;
    await WatadPrintReviewDialog.show(context);
    _modalOpen = false;
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusOmnibox());
    }
  }

  Future<void> _directPrintNow() async {
    final state = ref.read(printQueueProvider);
    if (state.items.isEmpty) {
      _toast.show(
        context,
        message: 'قائمة الطباعة فارغة — أضف صنفاً واحداً على الأقل.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
      items: state.items,
      template: state.selectedTemplate,
      options: state.options,
    );
    final prefs = ref.read(printerPreferencesProvider);
    final ok =
        await ref.read(printerPreferencesProvider.notifier).executeDirectPrint(
              pdfBytes: bytes,
              jobName: state.selectedTemplate.labelAr,
              preferredPrinterName:
                  prefs.printerForCategory(state.selectedTemplate.category),
              category: state.selectedTemplate.category,
              entityCode: state.selectedTemplate.name,
            );
    if (!mounted) return;
    _toast.show(
      context,
      message: ok
          ? 'تم إرسال مهمة الطباعة (${state.selectedTemplate.labelAr}) بنجاح'
          : 'تعذر الطباعة أو تم إلغاء النافذة',
      tone: ok ? WatadToastTone.success : WatadToastTone.info,
    );
  }

  Future<void> _savePdfNow() async {
    final state = ref.read(printQueueProvider);
    if (state.items.isEmpty) {
      _toast.show(
        context,
        message: 'قائمة الطباعة فارغة — أضف صنفاً واحداً على الأقل.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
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
      message: ok ? 'تم حفظ ملف PDF بنجاح' : 'تم إلغاء حفظ PDF',
      tone: ok ? WatadToastTone.success : WatadToastTone.info,
    );
  }

  void _syncRowControllers(List<PrintQueueItem> items) {
    final activeIds = {for (final i in items) i.id};
    final staleCtrls =
        _copyControllers.keys.where((k) => !activeIds.contains(k)).toList();
    for (final k in staleCtrls) {
      _copyControllers.remove(k)?.dispose();
    }
    final staleFocus =
        _copyFocusNodes.keys.where((k) => !activeIds.contains(k)).toList();
    for (final k in staleFocus) {
      _copyFocusNodes.remove(k)?.dispose();
    }
    for (final item in items) {
      final ctrl = _copyControllers.putIfAbsent(
        item.id,
        () => TextEditingController(text: '${item.copies}'),
      );
      _copyFocusNodes.putIfAbsent(item.id, () => FocusNode());
      final expected = '${item.copies}';
      if (!(_copyFocusNodes[item.id]?.hasFocus ?? false) &&
          ctrl.text != expected) {
        ctrl.text = expected;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final state = ref.watch(printQueueProvider);
    final notifier = ref.read(printQueueProvider.notifier);
    final prefs = ref.watch(printerPreferencesProvider);
    final allProducts = ref.watch(productsProvider).products;

    _syncRowControllers(state.items);
    final estimate = state.batchEstimate;
    final mappedPrinter =
        prefs.printerForCategory(state.selectedTemplate.category) ??
            'الافتراضي للنظام';

    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Top Header Bar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.indigo.tintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.indigo.tintBorder),
                        ),
                        child: Icon(
                          Icons.print_outlined,
                          size: 18,
                          color: colors.indigo.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'مركز الطباعة والتيكت والساينات',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'تصميم وطباعة استيكرات الباركود، تيكت الرفوف A4، والساينات الدعائية والموسمية',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'تراجع (Ctrl+Z)',
                        onPressed: state.canUndo ? notifier.undo : null,
                        icon: const Icon(Icons.undo_rounded, size: 17),
                      ),
                      IconButton(
                        tooltip: 'إعادة (Ctrl+Y)',
                        onPressed: state.canRedo ? notifier.redo : null,
                        icon: const Icon(Icons.redo_rounded, size: 17),
                      ),
                      _SummaryPill(
                        label: 'الأصناف',
                        value: '${state.totalUniqueItems}',
                        palette: colors.blue,
                      ),
                      _SummaryPill(
                        label: 'النسخ',
                        value: '${state.totalCopies}',
                        palette: colors.teal,
                      ),
                      _SummaryPill(
                        label: state.selectedTemplate.isThermalRoll
                            ? 'الاستيكرات'
                            : 'أوراق A4',
                        value: '${estimate.estimatedPages}',
                        palette: colors.emerald,
                      ),
                      OutlinedButton.icon(
                        onPressed: _openPrinterPrefs,
                        icon: const Icon(Icons.settings_outlined, size: 16),
                        label: const Text('إعدادات الطابعات'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2. Hero Rapid Entry Bar + Keyboard Cheat-Sheet Strip
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TapRegion(
                        groupId: _omniboxTapGroup,
                        onTapOutside: (_) => _removeOmniboxOverlay(),
                        child: CompositedTransformTarget(
                          link: _omniboxLayerLink,
                          child: SizedBox(
                            width: 350,
                            height: 38,
                            child: CallbackShortcuts(
                              bindings: {
                                const SingleActivator(
                                  LogicalKeyboardKey.arrowDown,
                                ): () {
                                  if (_omniboxSuggestions.isEmpty) return;
                                  setState(() {
                                    _omniboxHighlight = (_omniboxHighlight + 1) %
                                        _omniboxSuggestions.length;
                                  });
                                  _omniboxOverlay?.markNeedsBuild();
                                },
                                const SingleActivator(
                                  LogicalKeyboardKey.arrowUp,
                                ): () {
                                  if (_omniboxSuggestions.isEmpty) return;
                                  setState(() {
                                    _omniboxHighlight = (_omniboxHighlight -
                                            1 +
                                            _omniboxSuggestions.length) %
                                        _omniboxSuggestions.length;
                                  });
                                  _omniboxOverlay?.markNeedsBuild();
                                },
                              },
                              child: WatadTextField(
                                controller: _omniboxCtrl,
                                focusNode: _omniboxFocus,
                                hintText:
                                    'F2: امسح الباركود أو 5*كود أو اكتب اسم الصنف...',
                                prefixIcon: const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 17,
                                ),
                                onChanged: (v) =>
                                    _onOmniboxChanged(v, allProducts),
                                onSubmitted: (v) =>
                                    _submitOmnibox(v, allProducts),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius:
                              BorderRadius.circular(spacing.borderRadius),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'نسخ افتراضية:',
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 44,
                              height: 28,
                              child: TextField(
                                controller: _defaultCopiesCtrl,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style:
                                    context.tabularStyle(textTheme.labelMedium),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 5,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 38,
                        child: OutlinedButton.icon(
                          onPressed: _openAdvancedSearch,
                          icon: const Icon(Icons.search_rounded, size: 16),
                          label: const Text('بحث متقدم (F3)'),
                        ),
                      ),
                      SizedBox(
                        height: 38,
                        child: OutlinedButton.icon(
                          onPressed: _openBulkGroupImport,
                          icon: const Icon(
                            Icons.library_add_outlined,
                            size: 16,
                          ),
                          label: const Text('استيراد قسم / مجموعة (F4)'),
                        ),
                      ),
                      Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius:
                              BorderRadius.circular(spacing.borderRadius),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'توحيد الكل:',
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 44,
                              height: 28,
                              child: TextField(
                                controller: _bulkCopiesCtrl,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style:
                                    context.tabularStyle(textTheme.labelMedium),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 5,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            TextButton(
                              onPressed: state.items.isEmpty
                                  ? null
                                  : () {
                                      final n = int.tryParse(
                                            _bulkCopiesCtrl.text.trim(),
                                          ) ??
                                          1;
                                      notifier.setAllCopies(math.max(1, n));
                                      _focusOmnibox();
                                    },
                              child: const Text('تطبيق'),
                            ),
                          ],
                        ),
                      ),
                      if (state.items.isNotEmpty)
                        SizedBox(
                          height: 38,
                          child: OutlinedButton.icon(
                            onPressed: notifier.clearQueue,
                            icon: Icon(
                              Icons.delete_sweep_outlined,
                              size: 16,
                              color: colors.rose.primary,
                            ),
                            label: Text(
                              'مسح القائمة',
                              style: TextStyle(color: colors.rose.primary),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'F2 إدخال سريع (5*باركود) • F3 بحث متقدم • F4 استيراد قسم • +/- النسخ • Ctrl+Z تراجع • Ctrl+P معاينة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            // 3. Expanded Responsive Workspace
            Expanded(
              child: LayoutBuilder(
                builder: (_, cons) {
                  final wide = cons.maxWidth >= 1060 && cons.maxHeight >= 380;
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _buildQueuePanel(
                            state: state,
                            notifier: notifier,
                            colors: colors,
                            spacing: spacing,
                            textTheme: textTheme,
                          ),
                        ),
                        Container(width: 1, color: colors.border),
                        SizedBox(
                          width: 375,
                          child: _buildCustomizationPanel(
                            state: state,
                            notifier: notifier,
                            colors: colors,
                            spacing: spacing,
                            textTheme: textTheme,
                          ),
                        ),
                      ],
                    );
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 300,
                          child: _buildQueuePanel(
                            state: state,
                            notifier: notifier,
                            colors: colors,
                            spacing: spacing,
                            textTheme: textTheme,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildCustomizationPanel(
                          state: state,
                          notifier: notifier,
                          colors: colors,
                          spacing: spacing,
                          textTheme: textTheme,
                          shrinkWrap: true,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // 4. Pinned Bottom Summary Footer Bar (100% width, flush bottom)
            Container(
              key: const Key('print_studio_bottom_footer'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(color: colors.borderStrong, width: 1),
                ),
              ),
              child: LayoutBuilder(
                builder: (_, cons) {
                  final summaryGroup = Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _SummaryPill(
                        label: 'القالب',
                        value: state.selectedTemplate.labelAr,
                        palette: colors.indigo,
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.panel,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Color(state.options.colorTheme.primaryInt),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              state.options.designStyle.labelAr,
                              style: textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _SummaryPill(
                        label: 'الطابعة',
                        value: mappedPrinter,
                        palette: colors.blue,
                      ),
                      if (cons.maxWidth >= 1320)
                        Text(
                          '${estimate.totalLabels} ملصق  •  ${estimate.estimatedPages} ${state.selectedTemplate.isThermalRoll ? "استيكر" : "ورقة A4"}',
                          style: context.tabularStyle(
                            textTheme.labelMedium?.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  );
                  final actionsGroup = Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      SizedBox(
                        height: 36,
                        child: OutlinedButton.icon(
                          onPressed: _savePdfNow,
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 16,
                          ),
                          label: const Text('حفظ PDF'),
                        ),
                      ),
                      SizedBox(
                        height: 36,
                        child: OutlinedButton.icon(
                          onPressed: _directPrintNow,
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: const Text('طباعة فورية'),
                        ),
                      ),
                      SizedBox(
                        height: 36,
                        child: FilledButton.icon(
                          onPressed: _openPrintReview,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.emerald.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.preview_rounded, size: 16),
                          label: const Text('معاينة ومراجعة الطباعة (Ctrl+P)'),
                        ),
                      ),
                    ],
                  );

                  if (cons.maxWidth < 1040) {
                    return Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [summaryGroup, actionsGroup],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: summaryGroup),
                      const SizedBox(width: 12),
                      actionsGroup,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueuePanel({
    required PrintQueueState state,
    required PrintQueueNotifier notifier,
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
  }) {
    if (state.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            border: Border.all(color: colors.border),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: colors.indigo.tintBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: colors.indigo.tintBorder),
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      size: 26,
                      color: colors.indigo.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'قائمة الطباعة فارغة حالياً',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'ابدأ بالمسح السريع (F2) أو استخدم صيغة المضاعفة مثل 5*10001 أو اضغط F4 لاستيراد قسم كامل',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          border: Border.all(color: colors.border),
        ),
        child: LayoutBuilder(
          builder: (_, cons) {
            final tableW = cons.maxWidth > 720 ? cons.maxWidth : 720.0;
            return Scrollbar(
              controller: _gridHScroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _gridHScroll,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableW,
                  child: Column(
                    children: [
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: colors.panel,
                          border: Border(
                            bottom: BorderSide(color: colors.border),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: _StudioHeader('الصنف والكود والباركود'),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 118,
                              child: _StudioHeader(
                                'السعر الفعّال',
                                align: TextAlign.end,
                              ),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: _StudioHeader(
                                'المصدر',
                                align: TextAlign.center,
                              ),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 132,
                              child: _StudioHeader(
                                'النسخ',
                                align: TextAlign.center,
                              ),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 44,
                              child: _StudioHeader(
                                'حذف',
                                align: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: RepaintBoundary(
                          child: ListView.separated(
                            itemCount: state.items.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: colors.border),
                            itemBuilder: (_, idx) {
                              final item = state.items[idx];
                              final copyCtrl = _copyControllers[item.id]!;
                              final copyFocus = _copyFocusNodes[item.id]!;
                              final isSelected =
                                  state.selectedItem?.id == item.id;
                              final isFlashed = _flashedItemId == item.id;

                              final rowBg = isFlashed
                                  ? colors.emerald.tintBg
                                  : (isSelected
                                      ? colors.accentSubtle
                                      : (item.hasPromo
                                          ? colors.emerald.primary
                                              .withValues(alpha: 0.08)
                                          : (idx.isOdd
                                              ? colors.tableRowAlt
                                              : colors.surface)));

                              return GestureDetector(
                                onTap: () => notifier.selectItem(item.id),
                                child: Container(
                                  height: 56,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: rowBg,
                                    border: BorderDirectional(
                                      start: BorderSide(
                                        color: isFlashed
                                            ? colors.emerald.primary
                                            : (isSelected
                                                ? colors.accent
                                                : Colors.transparent),
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.productName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodySmall?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              '${item.productCode} • ${item.barcode} • ${item.unitName}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 118,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${WatadProduct.formatNumber(item.effectivePrice)} ج.م',
                                              style: context.tabularStyle(
                                                textTheme.bodySmall?.copyWith(
                                                  color: item.hasPromo
                                                      ? colors.emerald.primary
                                                      : colors.textPrimary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            if (item.hasPromo)
                                              Text(
                                                WatadProduct.formatNumber(
                                                  item.regularPrice,
                                                ),
                                                style: context.tabularStyle(
                                                  textTheme.labelSmall?.copyWith(
                                                    fontSize: 10,
                                                    color: colors.textMuted,
                                                    decoration: TextDecoration
                                                        .lineThrough,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 96,
                                        child: Center(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: item.hasPromo
                                                  ? colors.emerald.tintBg
                                                  : colors.panel,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: item.hasPromo
                                                    ? colors.emerald.tintBorder
                                                    : colors.border,
                                              ),
                                            ),
                                            child: Text(
                                              item.sourceTag,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style:
                                                  textTheme.labelSmall?.copyWith(
                                                fontSize: 10.5,
                                                color: item.hasPromo
                                                    ? colors.emerald.primary
                                                    : colors.textSecondary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 132,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: IconButton(
                                                padding: EdgeInsets.zero,
                                                onPressed: item.copies > 1
                                                    ? () =>
                                                        notifier.updateCopies(
                                                          item.id,
                                                          item.copies - 1,
                                                        )
                                                    : null,
                                                icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                  size: 16,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            SizedBox(
                                              width: 48,
                                              height: 30,
                                              child: TextField(
                                                controller: copyCtrl,
                                                focusNode: copyFocus,
                                                textAlign: TextAlign.center,
                                                keyboardType:
                                                    TextInputType.number,
                                                inputFormatters: [
                                                  FilteringTextInputFormatter
                                                      .digitsOnly,
                                                ],
                                                onTap: () {
                                                  notifier.selectItem(item.id);
                                                  copyCtrl.selection =
                                                      TextSelection(
                                                    baseOffset: 0,
                                                    extentOffset:
                                                        copyCtrl.text.length,
                                                  );
                                                },
                                                onChanged: (v) {
                                                  final n =
                                                      int.tryParse(v.trim());
                                                  if (n != null && n >= 1) {
                                                    notifier.updateCopies(
                                                      item.id,
                                                      n,
                                                    );
                                                  }
                                                },
                                                onSubmitted: (_) =>
                                                    _focusOmnibox(),
                                                style: context.tabularStyle(
                                                  textTheme.labelMedium
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                decoration: InputDecoration(
                                                  isDense: true,
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                    horizontal: 4,
                                                    vertical: 6,
                                                  ),
                                                  border: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      4,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            SizedBox(
                                              width: 28,
                                              height: 28,
                                              child: IconButton(
                                                padding: EdgeInsets.zero,
                                                onPressed: () =>
                                                    notifier.updateCopies(
                                                  item.id,
                                                  item.copies + 1,
                                                ),
                                                icon: const Icon(
                                                  Icons.add_circle_outline,
                                                  size: 16,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 44,
                                        child: Center(
                                          child: SizedBox(
                                            width: 30,
                                            height: 30,
                                            child: IconButton(
                                              padding: EdgeInsets.zero,
                                              tooltip: 'حذف من قائمة الطباعة',
                                              onPressed: () =>
                                                  notifier.removeItem(item.id),
                                              icon: Icon(
                                                Icons.delete_outline,
                                                size: 16,
                                                color: colors.rose.primary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCustomizationPanel({
    required PrintQueueState state,
    required PrintQueueNotifier notifier,
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
    bool shrinkWrap = false,
  }) {
    final tabBar = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.borderRadius),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          for (final tab in _StudioPanelTab.values)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _panelTab = tab),
                splashFactory: NoSplash.splashFactory,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: _panelTab == tab
                        ? colors.indigo.tintBg
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: _panelTab == tab
                          ? colors.indigo.tintBorder
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    tab.labelAr,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight:
                          _panelTab == tab ? FontWeight.w800 : FontWeight.w600,
                      color: _panelTab == tab
                          ? colors.indigo.primary
                          : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final presetsBar = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final preset in PrintStylePresets.all)
          InkWell(
            onTap: () => notifier.applyStylePreset(preset),
            splashFactory: NoSplash.splashFactory,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: state.options.colorTheme == preset.colorTheme
                    ? Color(preset.colorTheme.tintSurfaceInt)
                    : colors.surface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: state.options.colorTheme == preset.colorTheme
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
                  const SizedBox(width: 5),
                  Text(
                    preset.labelAr,
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: state.options.colorTheme == preset.colorTheme
                          ? Color(preset.colorTheme.primaryInt)
                          : colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    late final Widget activeSection;
    switch (_panelTab) {
      case _StudioPanelTab.size:
        final groups = <String, List<PrintTemplateType>>{};
        for (final t in PrintTemplateType.values) {
          groups.putIfAbsent(t.groupAr, () => []).add(t);
        }
        activeSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 5),
                child: Text(
                  entry.key,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final tpl in entry.value) ...[
                _TemplateCard(
                  template: tpl,
                  selected: state.selectedTemplate == tpl,
                  estimate: WatadPdfEngine.calculateEstimatedSheets(
                    state.items,
                    tpl,
                  ),
                  onTap: () => notifier.setTemplate(tpl),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ],
        );

      case _StudioPanelTab.style:
        final styles =
            PrintDesignStyle.stylesForTemplate(state.selectedTemplate);
        activeSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ثيمات موسمية سريعة (نقرة واحدة)',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            presetsBar,
            const SizedBox(height: 12),
            Text(
              'تخطيطات ${state.selectedTemplate.groupAr}',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (_, cons) {
                final cardW = (cons.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final style in styles)
                      SizedBox(
                        width: cardW,
                        child: PrintStyleThumbnailCard(
                          style: style,
                          colorTheme: state.options.colorTheme,
                          sketchPattern: state.options.sketchPattern,
                          selected: state.options.designStyle == style,
                          onTap: () => notifier.updateOptions(
                            state.options.copyWith(designStyle: style),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        );

      case _StudioPanelTab.themeSketch:
        final opts = state.options;
        activeSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ثيمات سريعة',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            presetsBar,
            const SizedBox(height: 12),
            Text(
              'لوحة الألوان',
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
                      onTap: () => notifier.updateOptions(
                        opts.copyWith(colorTheme: theme),
                      ),
                      splashFactory: NoSplash.splashFactory,
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: opts.colorTheme == theme
                              ? Color(theme.tintSurfaceInt)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: opts.colorTheme == theme
                                ? Color(theme.primaryInt)
                                : colors.border,
                            width: opts.colorTheme == theme ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Color(theme.primaryInt),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Container(
                              width: 7,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Color(theme.accentInt),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              theme.labelAr.split('—').first.trim(),
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
                if (p != null) {
                  notifier.updateOptions(opts.copyWith(sketchPattern: p));
                }
              },
            ),
            const SizedBox(height: 8),
            WatadToggleRow(
              label: 'تفعيل رسومات الخلفية',
              useSwitch: true,
              value: opts.showBackgroundSketches,
              onChanged: (v) => notifier.updateOptions(
                opts.copyWith(showBackgroundSketches: v),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'حدة ظهور السكيتش',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0;
                    i < PrintSketchIntensity.values.length;
                    i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: InkWell(
                      onTap: () => notifier.updateOptions(
                        opts.copyWith(
                          sketchIntensity: PrintSketchIntensity.values[i],
                        ),
                      ),
                      splashFactory: NoSplash.splashFactory,
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: opts.sketchIntensity ==
                                  PrintSketchIntensity.values[i]
                              ? colors.indigo.tintBg
                              : colors.surface,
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
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
    }

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
      children: [
        tabBar,
        const SizedBox(height: 10),
        activeSection,
      ],
    );

    return Container(
      color: colors.panel,
      child: shrinkWrap
          ? Padding(padding: const EdgeInsets.all(12), child: body)
          : SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: body,
            ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.selected,
    required this.estimate,
    required this.onTap,
  });

  final PrintTemplateType template;
  final bool selected;
  final PrintBatchEstimate estimate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final pal = template.isThermalRoll ? colors.blue : colors.emerald;

    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? pal.tintBg : colors.surface,
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          border: Border.all(
            color: selected ? pal.primary : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: pal.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: pal.tintBorder),
              ),
              child: Icon(
                template.isThermalRoll
                    ? Icons.qr_code_rounded
                    : Icons.article_outlined,
                size: 16,
                color: pal.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.labelAr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? pal.primary : colors.textPrimary,
                    ),
                  ),
                  Text(
                    template.dimensionsSummary,
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (estimate.estimatedPages > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.panel,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  '${estimate.estimatedPages} ${template.isThermalRoll ? "ملصق" : "ورقة"}',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? pal.primary : colors.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: palette.tintBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: palette.tintBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.primary,
                ),
          ),
          Text(
            value,
            style: context.tabularStyle(
              Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioHeader extends StatelessWidget {
  const _StudioHeader(this.label, {this.align = TextAlign.start});

  final String label;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: context.watadColors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}
