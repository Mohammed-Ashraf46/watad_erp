import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../products/models/product_models.dart';
import '../../promotions/models/promotion_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../engine/watad_pdf_engine.dart';
import '../models/print_models.dart';

/// State container for the Unified Print & Signage Studio queue.
@immutable
class PrintQueueState {
  const PrintQueueState({
    this.items = const [],
    this.selectedTemplate = PrintTemplateType.shelfTicketA4Grid21,
    this.options = const PrintTemplateOptions(),
    this.selectedItemId,
    this.canUndo = false,
    this.canRedo = false,
  });

  final List<PrintQueueItem> items;
  final PrintTemplateType selectedTemplate;
  final PrintTemplateOptions options;
  final String? selectedItemId;
  final bool canUndo;
  final bool canRedo;

  int get totalUniqueItems => items.length;

  int get totalCopies =>
      items.fold<int>(0, (sum, item) => sum + math.max(1, item.copies));

  PrintBatchEstimate get batchEstimate =>
      WatadPdfEngine.calculateEstimatedSheets(items, selectedTemplate);

  PrintQueueItem? get selectedItem {
    if (items.isEmpty) return null;
    if (selectedItemId != null) {
      for (final i in items) {
        if (i.id == selectedItemId) return i;
      }
    }
    return items.last;
  }

  PrintQueueState copyWith({
    List<PrintQueueItem>? items,
    PrintTemplateType? selectedTemplate,
    PrintTemplateOptions? options,
    String? selectedItemId,
    bool clearSelectedItem = false,
    bool? canUndo,
    bool? canRedo,
  }) {
    return PrintQueueState(
      items: items ?? this.items,
      selectedTemplate: selectedTemplate ?? this.selectedTemplate,
      options: options ?? this.options,
      selectedItemId:
          clearSelectedItem ? null : (selectedItemId ?? this.selectedItemId),
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
    );
  }
}

/// Manages queued labels/signs, copies, active template, styling presets,
/// keyboard selection, and bounded 30-step Undo/Redo history.
class PrintQueueNotifier extends Notifier<PrintQueueState> {
  static const int _maxUndoHistory = 30;

  int _seq = 1;
  final List<List<PrintQueueItem>> _undoStack = [];
  final List<List<PrintQueueItem>> _redoStack = [];

  @override
  PrintQueueState build() => const PrintQueueState();

  String _nextId() => 'pq_${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

  void _pushUndo() {
    _undoStack.add(List.of(state.items));
    if (_undoStack.length > _maxUndoHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  String _unitNameFor(WatadProduct product) {
    final base = product.baseUnit;
    final units = ref.read(unitsProvider);
    for (final u in units) {
      if (u.id == base.unitId) return u.nameAr;
    }
    return base.unitId;
  }

  PrintQueueItem _buildQueueItemForProduct(
    WatadProduct product, {
    ActiveProductOffer? activeOffer,
    required int copies,
    required String sourceTag,
  }) {
    final safeCopies = math.max(1, copies);
    final base = product.baseUnit;
    final primaryBarcode = base.barcodes.isNotEmpty
        ? base.barcodes.first.barcode
        : product.itemCode;
    final unitName = _unitNameFor(product);

    final double? promoPrice;
    final DateTime? promoEnd;
    final String? promoTitle;
    if (activeOffer != null && activeOffer.promoPrice < base.salePrice) {
      promoPrice = activeOffer.promoPrice;
      promoEnd = activeOffer.farthestActiveEndDate;
      promoTitle = activeOffer.campaignName;
    } else if (product.isPromoActive(base) && base.promoPrice != null) {
      promoPrice = base.promoPrice;
      promoEnd = base.promoEndDate;
      promoTitle = null;
    } else {
      promoPrice = null;
      promoEnd = null;
      promoTitle = null;
    }

    return PrintQueueItem(
      id: _nextId(),
      productId: product.id,
      productCode: product.itemCode,
      productName: product.nameAr,
      barcode: primaryBarcode,
      unitName: unitName,
      regularPrice: base.salePrice,
      promoPrice: promoPrice,
      promoEndDate: promoEnd,
      promoTitle: promoTitle,
      copies: safeCopies,
      sourceTag: promoPrice != null && sourceTag == 'يدوي'
          ? 'عرض نشط'
          : sourceTag,
    );
  }

  /// Adds or merges a product into the print queue, attaching [activeOffer]
  /// promo price/end-date automatically when present.
  PrintQueueItem addProduct(
    WatadProduct product, {
    ActiveProductOffer? activeOffer,
    int copies = 1,
    String sourceTag = 'يدوي',
  }) {
    _pushUndo();
    final safeCopies = math.max(1, copies);
    final candidate = _buildQueueItemForProduct(
      product,
      activeOffer: activeOffer,
      copies: safeCopies,
      sourceTag: sourceTag,
    );

    final existingIdx =
        state.items.indexWhere((i) => i.productId == product.id);
    if (existingIdx >= 0) {
      final existing = state.items[existingIdx];
      final updated = existing.copyWith(
        regularPrice: candidate.regularPrice,
        promoPrice: candidate.promoPrice,
        clearPromoPrice: candidate.promoPrice == null,
        promoEndDate: candidate.promoEndDate,
        clearPromoEndDate: candidate.promoEndDate == null,
        promoTitle: candidate.promoTitle,
        clearPromoTitle: candidate.promoTitle == null,
        copies: existing.copies + safeCopies,
        sourceTag: candidate.promoPrice != null ? 'مجلة عروض' : sourceTag,
      );
      final next = [
        for (var i = 0; i < state.items.length; i++)
          if (i == existingIdx) updated else state.items[i],
      ];
      state = state.copyWith(
        items: next,
        selectedItemId: updated.id,
        canUndo: _undoStack.isNotEmpty,
        canRedo: _redoStack.isNotEmpty,
      );
      return updated;
    }

    state = state.copyWith(
      items: [...state.items, candidate],
      selectedItemId: candidate.id,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
    return candidate;
  }

  /// Adds or merges a filtered batch of products (e.g., from `F4` bulk group import).
  int addProductsBatch(
    List<WatadProduct> products,
    Map<String, ActiveProductOffer> activeOffers, {
    int copies = 1,
    String sourceTag = 'استيراد قسم',
  }) {
    if (products.isEmpty) return 0;
    _pushUndo();
    final safeCopies = math.max(1, copies);
    final working = List<PrintQueueItem>.from(state.items);
    String? lastId = state.selectedItemId;

    for (final product in products) {
      final candidate = _buildQueueItemForProduct(
        product,
        activeOffer: activeOffers[product.id],
        copies: safeCopies,
        sourceTag: sourceTag,
      );
      final idx = working.indexWhere((i) => i.productId == product.id);
      if (idx >= 0) {
        final existing = working[idx];
        final updated = existing.copyWith(
          regularPrice: candidate.regularPrice,
          promoPrice: candidate.promoPrice,
          clearPromoPrice: candidate.promoPrice == null,
          promoEndDate: candidate.promoEndDate,
          clearPromoEndDate: candidate.promoEndDate == null,
          promoTitle: candidate.promoTitle,
          clearPromoTitle: candidate.promoTitle == null,
          copies: existing.copies + safeCopies,
          sourceTag: sourceTag,
        );
        working[idx] = updated;
        lastId = updated.id;
      } else {
        working.add(candidate);
        lastId = candidate.id;
      }
    }

    state = state.copyWith(
      items: working,
      selectedItemId: lastId,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
    return products.length;
  }

  void updateCopies(String itemId, int copies) {
    final safe = math.max(1, copies);
    final target = state.items.cast<PrintQueueItem?>().firstWhere(
          (i) => i?.id == itemId,
          orElse: () => null,
        );
    if (target == null || target.copies == safe) return;
    _pushUndo();
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == itemId) item.copyWith(copies: safe) else item,
      ],
      selectedItemId: itemId,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void setAllCopies(int copies) {
    if (state.items.isEmpty) return;
    final safe = math.max(1, copies);
    _pushUndo();
    state = state.copyWith(
      items: [for (final item in state.items) item.copyWith(copies: safe)],
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void removeItem(String itemId) {
    if (!state.items.any((i) => i.id == itemId)) return;
    _pushUndo();
    final remaining = state.items.where((i) => i.id != itemId).toList();
    final nextSelected = state.selectedItemId == itemId
        ? (remaining.isEmpty ? null : remaining.last.id)
        : state.selectedItemId;
    state = state.copyWith(
      items: remaining,
      selectedItemId: nextSelected,
      clearSelectedItem: remaining.isEmpty || nextSelected == null,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void clearQueue() {
    if (state.items.isEmpty) return;
    _pushUndo();
    state = state.copyWith(
      items: const [],
      clearSelectedItem: true,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  void selectItem(String? itemId) {
    if (itemId == null) {
      state = state.copyWith(clearSelectedItem: true);
      return;
    }
    if (state.items.any((i) => i.id == itemId)) {
      state = state.copyWith(selectedItemId: itemId);
    }
  }

  void selectNextItem() {
    if (state.items.isEmpty) return;
    final idx = state.items.indexWhere((i) => i.id == state.selectedItemId);
    final nextIdx = idx < 0 ? 0 : (idx + 1) % state.items.length;
    state = state.copyWith(selectedItemId: state.items[nextIdx].id);
  }

  void selectPreviousItem() {
    if (state.items.isEmpty) return;
    final idx = state.items.indexWhere((i) => i.id == state.selectedItemId);
    final prevIdx = idx <= 0 ? state.items.length - 1 : idx - 1;
    state = state.copyWith(selectedItemId: state.items[prevIdx].id);
  }

  void incrementSelectedCopies(int delta) {
    final sel = state.selectedItem;
    if (sel == null) return;
    updateCopies(sel.id, math.max(1, sel.copies + delta));
  }

  void removeSelectedItem() {
    final sel = state.selectedItem;
    if (sel == null) return;
    removeItem(sel.id);
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    _redoStack.add(List.of(state.items));
    final prev = _undoStack.removeLast();
    state = state.copyWith(
      items: prev,
      selectedItemId: prev.isEmpty ? null : prev.last.id,
      clearSelectedItem: prev.isEmpty,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    _undoStack.add(List.of(state.items));
    final next = _redoStack.removeLast();
    state = state.copyWith(
      items: next,
      selectedItemId: next.isEmpty ? null : next.last.id,
      clearSelectedItem: next.isEmpty,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
    return true;
  }

  void setTemplate(PrintTemplateType template) {
    final compatStyle = PrintDesignStyle.compatibleForTemplate(
      state.options.designStyle,
      template,
    );
    state = state.copyWith(
      selectedTemplate: template,
      options: state.options.copyWith(designStyle: compatStyle),
    );
  }

  void updateOptions(PrintTemplateOptions options) {
    final compatStyle = PrintDesignStyle.compatibleForTemplate(
      options.designStyle,
      state.selectedTemplate,
    );
    state = state.copyWith(
      options: options.copyWith(designStyle: compatStyle),
    );
  }

  /// Applies a curated 1-click seasonal/style preset while preserving the active
  /// physical size template.
  void applyStylePreset(PrintStylePreset preset) {
    final recommended = preset.recommendedStyleFor(state.selectedTemplate);
    state = state.copyWith(
      options: state.options.copyWith(
        colorTheme: preset.colorTheme,
        sketchPattern: preset.sketchPattern,
        customBannerTitle: preset.customBannerTitle,
        designStyle: recommended,
        showBackgroundSketches: preset.showBackgroundSketches,
      ),
    );
  }

  /// Replaces the queue with all items from a [PromotionCampaign] and switches
  /// to the requested shelf-ticket/signage [template].
  void loadFromPromotionCampaign(
    PromotionCampaign campaign, {
    PrintTemplateType template = PrintTemplateType.shelfTicketA4Grid21,
  }) {
    _pushUndo();
    final queued = [
      for (final item in campaign.items)
        PrintQueueItem(
          id: _nextId(),
          productId: item.productId,
          productCode: item.productCode,
          productName: item.productName,
          barcode: (item.barcode != null && item.barcode!.isNotEmpty)
              ? item.barcode!
              : item.productCode,
          unitName: item.unitName,
          regularPrice: item.regularPrice,
          promoPrice: item.promoPrice,
          promoEndDate: campaign.endDate,
          promoTitle: campaign.name,
          copies: 1,
          sourceTag: 'مجلة عروض',
        ),
    ];
    final compatStyle = PrintDesignStyle.compatibleForTemplate(
      state.options.designStyle,
      template,
    );
    state = state.copyWith(
      items: queued,
      selectedTemplate: template,
      selectedItemId: queued.isEmpty ? null : queued.first.id,
      clearSelectedItem: queued.isEmpty,
      options: state.options.copyWith(designStyle: compatStyle),
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }

  /// Loads price-updated lines (or falls back to all distinct lines if none
  /// changed selling price) from a [PurchaseInvoice].
  ({int count, bool priceChangesOnly}) loadFromPurchaseInvoice(
    PurchaseInvoice invoice,
    List<WatadProduct> allProducts, {
    bool onlyPriceChanged = true,
  }) {
    _pushUndo();
    final changedLines =
        invoice.lines.where((l) => l.hasSellingPriceChanged).toList();
    final useChanged = onlyPriceChanged && changedLines.isNotEmpty;
    final sourceLines = useChanged ? changedLines : invoice.lines;

    final seenProductIds = <String>{};
    final queued = <PrintQueueItem>[];
    final prodById = {for (final p in allProducts) p.id: p};

    for (final line in sourceLines) {
      if (!seenProductIds.add(line.productId)) continue;
      final prod = prodById[line.productId];
      final regularPrice = line.sellingPrice > 0
          ? line.sellingPrice
          : (prod?.baseUnit.salePrice ?? 0.0);
      final barcode = (line.primaryBarcode != null &&
              line.primaryBarcode!.trim().isNotEmpty)
          ? line.primaryBarcode!
          : (prod != null && prod.baseUnit.barcodes.isNotEmpty
              ? prod.baseUnit.barcodes.first.barcode
              : line.productCode);

      queued.add(
        PrintQueueItem(
          id: _nextId(),
          productId: line.productId,
          productCode: line.productCode,
          productName: line.productName,
          barcode: barcode,
          unitName: prod != null ? _unitNameFor(prod) : line.unitName,
          regularPrice: regularPrice,
          copies: 1,
          sourceTag: useChanged ? 'تغيير سعر' : 'فاتورة شراء',
        ),
      );
    }

    final compatStyle = PrintDesignStyle.compatibleForTemplate(
      state.options.designStyle,
      PrintTemplateType.shelfTicketA4Grid21,
    );
    state = state.copyWith(
      items: queued,
      selectedTemplate: PrintTemplateType.shelfTicketA4Grid21,
      selectedItemId: queued.isEmpty ? null : queued.first.id,
      clearSelectedItem: queued.isEmpty,
      options: state.options.copyWith(designStyle: compatStyle),
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
    return (count: queued.length, priceChangesOnly: useChanged);
  }

  /// Loads a list of catalog products into the print queue.
  void loadFromProducts(
    List<WatadProduct> products,
    Map<String, ActiveProductOffer> activeOffers, {
    String sourceTag = 'دليل الأصناف',
  }) {
    _pushUndo();
    final queued = [
      for (final p in products)
        _buildQueueItemForProduct(
          p,
          activeOffer: activeOffers[p.id],
          copies: 1,
          sourceTag: sourceTag,
        ),
    ];
    state = state.copyWith(
      items: queued,
      selectedItemId: queued.isEmpty ? null : queued.first.id,
      clearSelectedItem: queued.isEmpty,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
    );
  }
}

final printQueueProvider =
    NotifierProvider<PrintQueueNotifier, PrintQueueState>(
  PrintQueueNotifier.new,
);

/// Manages per-category default system printers and dispatches real Windows
/// print jobs & PDF shares with graceful test/headless fallbacks.
class PrinterPreferencesNotifier extends Notifier<PrinterPreferences> {
  @override
  PrinterPreferences build() => const PrinterPreferences();

  void updatePreferences(PrinterPreferences prefs) {
    state = prefs;
  }

  void setPrinterForCategory(
    PrintPrinterCategory category,
    String? printerName,
  ) {
    final clean =
        (printerName != null && printerName.trim().isNotEmpty)
            ? printerName.trim()
            : null;
    state = switch (category) {
      PrintPrinterCategory.barcodeThermal =>
        state.copyWith(barcodeThermalPrinterName: clean, clearBarcode: clean == null),
      PrintPrinterCategory.a4Laser =>
        state.copyWith(a4LaserPrinterName: clean, clearA4: clean == null),
      PrintPrinterCategory.posReceipt80mm =>
        state.copyWith(posReceipt80mmPrinterName: clean, clearPos80: clean == null),
    };
  }

  /// Safely discovers installed system printers (returns empty list in headless tests).
  Future<List<Printer>> discoverSystemPrinters() async {
    try {
      return await Printing.listPrinters();
    } catch (_) {
      return const <Printer>[];
    }
  }

  /// Dispatches [pdfBytes] directly to [preferredPrinterName] when available,
  /// otherwise falls back to the OS print dialog (`Printing.layoutPdf`).
  Future<bool> executeDirectPrint({
    required Uint8List pdfBytes,
    required String jobName,
    String? preferredPrinterName,
    PrintPrinterCategory category = PrintPrinterCategory.a4Laser,
    String entityCode = 'PRINT-JOB',
  }) async {
    final targetName =
        preferredPrinterName ?? state.printerForCategory(category);
    var dispatched = false;
    var usedPrinterLabel = 'طابعة النظام الافتراضية';

    try {
      final printers = await discoverSystemPrinters();
      Printer? matched;
      if (targetName != null && targetName.isNotEmpty) {
        for (final p in printers) {
          if (p.name == targetName || p.url == targetName) {
            matched = p;
            break;
          }
        }
      }

      if (matched != null) {
        usedPrinterLabel = matched.name;
        dispatched = await Printing.directPrintPdf(
          printer: matched,
          onLayout: (_) async => pdfBytes,
          name: jobName,
        );
      } else {
        dispatched = await Printing.layoutPdf(
          onLayout: (_) async => pdfBytes,
          name: jobName,
        );
      }
    } catch (_) {
      dispatched = false;
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.printing,
          action: AuditAction.exported,
          severity: AuditSeverity.info,
          entityType: 'print_job',
          entityId: 'prt_${DateTime.now().microsecondsSinceEpoch}',
          entityCode: entityCode,
          entityTitle: jobName,
          summaryAr:
              'إرسال أمر طباعة "$jobName" (${category.labelAr} — $usedPrinterLabel)',
        );
    return dispatched;
  }

  /// Exports/saves [pdfBytes] cleanly using system PDF share/save dialog and
  /// logs an audit event.
  Future<bool> savePdfFile({
    required Uint8List pdfBytes,
    required String suggestedFileName,
    String entityCode = 'PDF-EXPORT',
  }) async {
    var saved = false;
    try {
      saved = await Printing.sharePdf(
        bytes: pdfBytes,
        filename: suggestedFileName,
      );
    } catch (_) {
      saved = false;
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.printing,
          action: AuditAction.exported,
          severity: AuditSeverity.info,
          entityType: 'pdf_export',
          entityId: 'pdf_${DateTime.now().microsecondsSinceEpoch}',
          entityCode: entityCode,
          entityTitle: suggestedFileName,
          summaryAr: 'تصدير ملف PDF "$suggestedFileName"',
        );
    return saved;
  }
}

final printerPreferencesProvider =
    NotifierProvider<PrinterPreferencesNotifier, PrinterPreferences>(
  PrinterPreferencesNotifier.new,
);
