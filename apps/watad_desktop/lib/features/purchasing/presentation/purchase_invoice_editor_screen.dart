import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../printing/providers/print_providers.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../models/goods_receipt_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';
import '../providers/goods_receipts_provider.dart';
import '../providers/purchase_invoices_provider.dart';
import '../providers/purchase_orders_provider.dart';
import '../utils/goods_receipt_engine.dart';
import '../utils/purchase_invoice_engine.dart';
import '../utils/purchase_order_line_factory.dart';
import 'widgets/import_grns_dialog.dart';
import 'widgets/import_purchase_orders_dialog.dart';
import 'widgets/paper_invoice_cost_calculator_dialog.dart';
import 'widgets/post_invoice_price_review_dialog.dart';
import 'widgets/product_advanced_search_dialog.dart';
import 'widgets/purchase_order_editor_dialogs.dart';
import 'widgets/record_invoice_payment_dialog.dart';
import 'widgets/watad_floating_toast.dart';
import 'widgets/watad_supplier_picker_field.dart';
import 'widgets/watad_unified_discount_field.dart';

@immutable
class _InvoiceUndoSnapshot {
  const _InvoiceUndoSnapshot({
    required this.lines,
    required this.headerDiscountType,
    required this.headerDiscountValue,
  });

  final List<PurchaseInvoiceLine> lines;
  final HeaderDiscountType headerDiscountType;
  final double headerDiscountValue;
}

class _RowControllers {
  _RowControllers(PurchaseInvoiceLine line)
      : qtyCtrl = TextEditingController(
          text: line.receivedQty % 1 == 0
              ? line.receivedQty.toStringAsFixed(0)
              : line.receivedQty.toStringAsFixed(2),
        ),
        bonusCtrl = TextEditingController(
          text: line.bonusQty % 1 == 0
              ? line.bonusQty.toStringAsFixed(0)
              : line.bonusQty.toStringAsFixed(2),
        ),
        costCtrl = TextEditingController(
          text: line.unitNetCost.toStringAsFixed(2),
        ),
        sellCtrl = TextEditingController(
          text: line.sellingPrice.toStringAsFixed(2),
        ),
        uomFocus = FocusNode(),
        qtyFocus = FocusNode(),
        bonusFocus = FocusNode(),
        costFocus = FocusNode(),
        sellFocus = FocusNode();

  final TextEditingController qtyCtrl;
  final TextEditingController bonusCtrl;
  final TextEditingController costCtrl;
  final TextEditingController sellCtrl;

  final FocusNode uomFocus;
  final FocusNode qtyFocus;
  final FocusNode bonusFocus;
  final FocusNode costFocus;
  final FocusNode sellFocus;

  List<FocusNode> get cellNodes => [
        uomFocus,
        qtyFocus,
        bonusFocus,
        costFocus,
        sellFocus,
      ];

  void syncFromLine(PurchaseInvoiceLine line) {
    qtyCtrl.text = line.receivedQty % 1 == 0
        ? line.receivedQty.toStringAsFixed(0)
        : line.receivedQty.toStringAsFixed(2);
    bonusCtrl.text = line.bonusQty % 1 == 0
        ? line.bonusQty.toStringAsFixed(0)
        : line.bonusQty.toStringAsFixed(2);
    costCtrl.text = line.unitNetCost.toStringAsFixed(2);
    sellCtrl.text = line.sellingPrice.toStringAsFixed(2);
  }

  void dispose() {
    qtyCtrl.dispose();
    bonusCtrl.dispose();
    costCtrl.dispose();
    sellCtrl.dispose();
    uomFocus.dispose();
    qtyFocus.dispose();
    bonusFocus.dispose();
    costFocus.dispose();
    sellFocus.dispose();
  }
}

/// Full keyboard-first, Net-First Purchase Invoice Editor (`فاتورة الشراء`).
class PurchaseInvoiceEditorScreen extends ConsumerStatefulWidget {
  const PurchaseInvoiceEditorScreen({
    super.key,
    this.tabId,
    this.invoiceId,
    this.sourcePurchaseOrderId,
    this.sourceGrnId,
  });

  final String? tabId;
  final String? invoiceId;
  final String? sourcePurchaseOrderId;
  final String? sourceGrnId;

  @override
  ConsumerState<PurchaseInvoiceEditorScreen> createState() =>
      _PurchaseInvoiceEditorScreenState();
}

class _PurchaseInvoiceEditorScreenState
    extends ConsumerState<PurchaseInvoiceEditorScreen> {
  static const int _maxUndoDepth = 30;

  // Document Identity & Header State
  String? _activeInvoiceId;
  int _sequenceNumber = 0;
  PurchaseInvoiceStatus _status = PurchaseInvoiceStatus.draft;
  String? _supplierId;
  String? _warehouseId;
  DateTime _invoiceDate = DateTime.now();
  DateTime? _dueDate;
  PurchasePaymentMethod _paymentMethod = PurchasePaymentMethod.credit;
  double _paidAmount = 0;
  HeaderDiscountType _headerDiscountType = HeaderDiscountType.percent;
  double _headerDiscountValue = 0;
  List<String> _linkedPurchaseOrderIds = [];
  List<String> _linkedPurchaseOrderCodes = [];
  List<String> _linkedGrnIds = [];
  List<String> _linkedGrnCodes = [];
  String? _autoGrnCode;
  DateTime? _postedAt;
  String? _postedBy;
  String? _cancellationReason;

  // Lines & Undo/Redo
  List<PurchaseInvoiceLine> _lines = [];
  final Map<String, _RowControllers> _rowCtrls = {};
  final List<_InvoiceUndoSnapshot> _undoStack = [];
  final List<_InvoiceUndoSnapshot> _redoStack = [];
  bool _isDirty = false;
  bool _isHeaderExpanded = true;
  String? _validationError;

  // Quick Entry State
  String? _quickSelectedUnitId;
  List<WatadProduct> _nameSuggestions = const [];
  Timer? _suggestDebounce;

  // Controllers & FocusNodes
  final TextEditingController _supplierSearchCtrl = TextEditingController();
  final TextEditingController _paperNoCtrl = TextEditingController();
  final TextEditingController _paperTotalCtrl = TextEditingController();
  final TextEditingController _paidAmountCtrl = TextEditingController(text: '0');
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _quickCodeCtrl = TextEditingController();
  final TextEditingController _quickQtyCtrl = TextEditingController(text: '1');
  final TextEditingController _discountCtrl = TextEditingController(text: '0');

  final FocusNode _supplierFocus = FocusNode();
  final FocusNode _paperNoFocus = FocusNode();
  final FocusNode _quickCodeFocus = FocusNode();
  final FocusNode _quickQtyFocus = FocusNode();
  final ScrollController _gridVerticalCtrl = ScrollController();
  final ScrollController _gridHorizontalCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  int _focusedRowIndex = -1;

  bool get _isReadOnly =>
      _status == PurchaseInvoiceStatus.posted ||
      _status == PurchaseInvoiceStatus.cancelled;

  @override
  void initState() {
    super.initState();
    _hydrateInitialState();
    HardwareKeyboard.instance.addHandler(_handleGlobalHardwareKey);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_isReadOnly) {
        if (widget.sourcePurchaseOrderId != null || widget.sourceGrnId != null) {
          _paperNoFocus.requestFocus();
        } else if (widget.invoiceId == null) {
          _supplierFocus.requestFocus();
        } else {
          _quickCodeFocus.requestFocus();
        }
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalHardwareKey);
    _suggestDebounce?.cancel();
    _toast.dismiss();
    _supplierSearchCtrl.dispose();
    _paperNoCtrl.dispose();
    _paperTotalCtrl.dispose();
    _paidAmountCtrl.dispose();
    _notesCtrl.dispose();
    _quickCodeCtrl.dispose();
    _quickQtyCtrl.dispose();
    _discountCtrl.dispose();
    _supplierFocus.dispose();
    _paperNoFocus.dispose();
    _quickCodeFocus.dispose();
    _quickQtyFocus.dispose();
    _gridVerticalCtrl.dispose();
    _gridHorizontalCtrl.dispose();
    for (final c in _rowCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _hydrateInitialState() {
    final invoices = ref.read(purchaseInvoicesProvider);
    final warehouses = ref.read(warehousesProvider);
    final partners = ref.read(partnersProvider);
    final products = ref.read(productsProvider).products;

    if (widget.invoiceId != null) {
      final existing = invoices.cast<PurchaseInvoice?>().firstWhere(
            (i) => i?.id == widget.invoiceId,
            orElse: () => null,
          );
      if (existing != null) {
        _activeInvoiceId = existing.id;
        _sequenceNumber = existing.sequenceNumber;
        _status = existing.status;
        _supplierId = existing.supplierId;
        _supplierSearchCtrl.text = existing.supplierNameSnapshot;
        _warehouseId = existing.warehouseId;
        _invoiceDate = existing.invoiceDate;
        _dueDate = existing.dueDate;
        _paymentMethod = switch (existing.paymentMethod) {
          PurchasePaymentMethod.cash ||
          PurchasePaymentMethod.bankTransfer =>
            PurchasePaymentMethod.cash,
          PurchasePaymentMethod.credit ||
          PurchasePaymentMethod.partialCash =>
            PurchasePaymentMethod.credit,
        };
        _paidAmount = existing.paidAmount;
        _paidAmountCtrl.text = existing.paidAmount.toStringAsFixed(2);
        _headerDiscountType = existing.headerDiscountType;
        _headerDiscountValue = existing.headerDiscountValue;
        _discountCtrl.text = existing.headerDiscountValue % 1 == 0
            ? existing.headerDiscountValue.toStringAsFixed(0)
            : existing.headerDiscountValue.toStringAsFixed(2);
        _paperNoCtrl.text = existing.supplierInvoiceNumber ?? '';
        if (existing.paperInvoiceTotal != null) {
          _paperTotalCtrl.text = existing.paperInvoiceTotal!.toStringAsFixed(2);
        }
        _notesCtrl.text = existing.notes;
        _linkedPurchaseOrderIds = List.of(existing.linkedPurchaseOrderIds);
        _linkedPurchaseOrderCodes = List.of(existing.linkedPurchaseOrderCodes);
        _linkedGrnIds = List.of(existing.linkedGrnIds);
        _linkedGrnCodes = List.of(existing.linkedGrnCodes);
        _autoGrnCode = existing.autoGrnCode;
        _postedAt = existing.postedAt;
        _postedBy = existing.postedBy;
        _cancellationReason = existing.cancellationReason;
        _lines = List.of(existing.lines);
        for (final l in _lines) {
          _rowCtrls[l.lineId] = _RowControllers(l);
        }
        return;
      }
    }

    if (widget.sourcePurchaseOrderId != null) {
      final po =
          ref.read(purchaseOrdersProvider).byId(widget.sourcePurchaseOrderId!);
      if (po != null) {
        _supplierId = po.supplierId;
        _supplierSearchCtrl.text = po.supplierNameSnapshot;
        _warehouseId = po.warehouseId;
        _notesCtrl.text = po.notes;
        _linkedPurchaseOrderIds = [po.id];
        _linkedPurchaseOrderCodes = [po.code];
        final sup = partners.cast<WatadPartner?>().firstWhere(
              (p) => p?.id == po.supplierId,
              orElse: () => null,
            );
        if (sup != null && sup.paymentDays > 0) {
          _dueDate = _invoiceDate.add(Duration(days: sup.paymentDays));
        }
        _lines = PurchaseInvoiceEngine.buildDraftLinesFromPurchaseOrder(
          po,
          products,
        );
        for (final l in _lines) {
          _rowCtrls[l.lineId] = _RowControllers(l);
        }
        _isDirty = true;
        return;
      }
    }

    if (widget.sourceGrnId != null) {
      final grn =
          ref.read(goodsReceiptsProvider.notifier).byId(widget.sourceGrnId!);
      if (grn != null) {
        _supplierId = grn.supplierId;
        _supplierSearchCtrl.text = grn.supplierNameSnapshot;
        _warehouseId = grn.warehouseId;
        _notesCtrl.text = grn.notes;
        _linkedGrnIds = [grn.id];
        _linkedGrnCodes = [grn.code];
        _linkedPurchaseOrderIds = List.of(grn.linkedPurchaseOrderIds);
        _linkedPurchaseOrderCodes = List.of(grn.linkedPurchaseOrderCodes);
        final sup = partners.cast<WatadPartner?>().firstWhere(
              (p) => p?.id == grn.supplierId,
              orElse: () => null,
            );
        if (sup != null && sup.paymentDays > 0) {
          _dueDate = _invoiceDate.add(Duration(days: sup.paymentDays));
        }
        _lines = GoodsReceiptEngine.buildInvoiceLinesFromGrn(grn, products);
        for (final l in _lines) {
          _rowCtrls[l.lineId] = _RowControllers(l);
        }
        _isDirty = true;
        return;
      }
    }

    // New direct invoice defaults
    final defaultWh = warehouses.cast<WatadWarehouse?>().firstWhere(
          (w) => w != null && w.isActive && w.isDefaultPurchase,
          orElse: () => warehouses.isNotEmpty ? warehouses.first : null,
        );
    _warehouseId = defaultWh?.id;
  }

  // ── Keyboard Shortcuts ──────────────────────────────────────────────────────
  bool _handleGlobalHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    final isCtrl = HardwareKeyboard.instance.isControlPressed;

    if (key == LogicalKeyboardKey.f1 && !_isReadOnly) {
      _supplierFocus.requestFocus();
      return true;
    }
    if (key == LogicalKeyboardKey.f2 && !_isReadOnly) {
      _quickCodeFocus.requestFocus();
      _quickCodeCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _quickCodeCtrl.text.length,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.f3 && !_isReadOnly) {
      _openAdvancedSearch();
      return true;
    }
    if (key == LogicalKeyboardKey.f4 && !_isReadOnly && _lines.isNotEmpty) {
      final targetIdx = (_focusedRowIndex >= 0 && _focusedRowIndex < _lines.length)
          ? _focusedRowIndex
          : _lines.length - 1;
      _openPaperCalculator(targetIdx);
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyZ && !_isReadOnly) {
      _undo();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyY && !_isReadOnly) {
      _redo();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyS && !_isReadOnly) {
      _saveDraft();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.enter && !_isReadOnly) {
      _approveAndPost();
      return true;
    }
    return false;
  }

  // ── Undo / Redo ─────────────────────────────────────────────────────────────
  void _pushUndo() {
    _undoStack.add(
      _InvoiceUndoSnapshot(
        lines: List.of(_lines),
        headerDiscountType: _headerDiscountType,
        headerDiscountValue: _headerDiscountValue,
      ),
    );
    if (_undoStack.length > _maxUndoDepth) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _applySnapshot(_InvoiceUndoSnapshot snap) {
    setState(() {
      _lines = List.of(snap.lines);
      _headerDiscountType = snap.headerDiscountType;
      _headerDiscountValue = snap.headerDiscountValue;
      _discountCtrl.text = snap.headerDiscountValue % 1 == 0
          ? snap.headerDiscountValue.toStringAsFixed(0)
          : snap.headerDiscountValue.toStringAsFixed(2);
      _syncRowControllersMap();
      _syncPaymentWithNetTotal();
      _isDirty = true;
    });
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(
      _InvoiceUndoSnapshot(
        lines: List.of(_lines),
        headerDiscountType: _headerDiscountType,
        headerDiscountValue: _headerDiscountValue,
      ),
    );
    _applySnapshot(_undoStack.removeLast());
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(
      _InvoiceUndoSnapshot(
        lines: List.of(_lines),
        headerDiscountType: _headerDiscountType,
        headerDiscountValue: _headerDiscountValue,
      ),
    );
    _applySnapshot(_redoStack.removeLast());
  }

  void _syncRowControllersMap() {
    final activeIds = {for (final l in _lines) l.lineId};
    final toRemove = _rowCtrls.keys.where((k) => !activeIds.contains(k)).toList();
    for (final k in toRemove) {
      _rowCtrls.remove(k)?.dispose();
    }
    for (final l in _lines) {
      final ctrl = _rowCtrls[l.lineId];
      if (ctrl == null) {
        _rowCtrls[l.lineId] = _RowControllers(l);
      } else {
        ctrl.syncFromLine(l);
      }
    }
  }

  // ── Pure Computed Totals ────────────────────────────────────────────────────
  double get _linesSubtotal =>
      _lines.fold(0.0, (sum, l) => sum + l.lineNetTotal);

  double get _headerDiscountAmount {
    final sub = _linesSubtotal;
    if (_headerDiscountValue <= 0 || sub <= 0) return 0.0;
    if (_headerDiscountType == HeaderDiscountType.percent) {
      return (sub * (_headerDiscountValue.clamp(0.0, 100.0) / 100))
          .clamp(0.0, sub);
    }
    return _headerDiscountValue.clamp(0.0, sub);
  }

  double get _netTotal => math.max(0.0, _linesSubtotal - _headerDiscountAmount);

  double get _effectivePaidAmount => switch (_paymentMethod) {
        PurchasePaymentMethod.cash ||
        PurchasePaymentMethod.bankTransfer =>
          _netTotal,
        PurchasePaymentMethod.credit => 0.0,
        PurchasePaymentMethod.partialCash => _paidAmount.clamp(0.0, _netTotal),
      };

  double get _remainingDue => math.max(0.0, _netTotal - _effectivePaidAmount);

  double? get _paperTotalParsed {
    final raw = _paperTotalCtrl.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  void _syncPaymentWithNetTotal() {
    if (_paymentMethod == PurchasePaymentMethod.cash ||
        _paymentMethod == PurchasePaymentMethod.bankTransfer) {
      _paidAmount = _netTotal;
      _paidAmountCtrl.text = _netTotal.toStringAsFixed(2);
    } else if (_paymentMethod == PurchasePaymentMethod.credit) {
      _paidAmount = 0;
      _paidAmountCtrl.text = '0';
    }
  }

  // ── Item Entry Helpers ──────────────────────────────────────────────────────
  void _addProductToInvoice(
    WatadProduct product, {
    ProductUnitConfig? unitOverride,
    double qty = 1,
    String? flavorLabel,
  }) {
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final unit = unitOverride ??
        PurchaseOrderLineFactory.selectDefaultPurchaseUnit(product);
    final factor = unit.conversionFactor;
    final uName = unitNames[unit.unitId] ?? 'وحدة';
    final label = factor > 1 ? '$uName × ${factor.toInt()}' : uName;

    _pushUndo();
    setState(() {
      // Merge with existing line if same product + unit + non-PO-linked
      final existingIdx = _lines.indexWhere(
        (l) =>
            l.productId == product.id &&
            l.unitId == unit.unitId &&
            l.sourcePurchaseOrderId == null,
      );
      if (existingIdx >= 0) {
        final existing = _lines[existingIdx];
        final updated = existing.copyWith(
          receivedQty: existing.receivedQty + qty,
        );
        _lines[existingIdx] = updated;
        _rowCtrls[updated.lineId]?.syncFromLine(updated);
      } else {
        final baseNet =
            (product.lastNetCost > 0 ? product.lastNetCost : product.averageCost) *
                factor;
        final catalogPrice = product.effectiveSalePrice(product.baseUnit);
        final newLine = PurchaseInvoiceLine(
          lineId:
              'pil_${DateTime.now().microsecondsSinceEpoch}_${_lines.length + 1}',
          productId: product.id,
          productCode: product.itemCode,
          productName: product.nameAr,
          primaryBarcode: unit.barcodes.isNotEmpty
              ? unit.barcodes.first.barcode
              : null,
          unitId: unit.unitId,
          unitName: label,
          conversionFactor: factor,
          receivedQty: qty,
          unitNetCost: baseNet > 0 ? baseNet : 0,
          lastNetCostSnapshot: baseNet,
          sellingPrice: catalogPrice,
          catalogSellingPriceSnapshot: catalogPrice,
          lineNote: flavorLabel != null ? 'نكهة: $flavorLabel' : null,
        );
        _lines.add(newLine);
        _rowCtrls[newLine.lineId] = _RowControllers(newLine);
      }
      _syncPaymentWithNetTotal();
      _isDirty = true;
      _validationError = null;
      _nameSuggestions = const [];
    });

    _quickCodeCtrl.clear();
    _quickQtyCtrl.text = '1';
    _quickSelectedUnitId = null;
    _quickCodeFocus.requestFocus();
  }

  void _handleQuickEntrySubmit() {
    final query = _quickCodeCtrl.text.trim();
    if (query.isEmpty) return;

    final allProducts = ref.read(productsProvider).products;
    final index = ProductFastIndex.fromProducts(allProducts);
    final qty = math.max(
      0.001,
      double.tryParse(_quickQtyCtrl.text.trim()) ?? 1,
    );

    final exact = index.lookupExact(query);
    if (exact != null) {
      ProductUnitConfig? uOverride = exact.matchedUnit;
      if (_quickSelectedUnitId != null) {
        uOverride = exact.product.units.cast<ProductUnitConfig?>().firstWhere(
              (u) => u?.unitId == _quickSelectedUnitId,
              orElse: () => exact.matchedUnit,
            );
      }
      _addProductToInvoice(
        exact.product,
        unitOverride: uOverride,
        qty: qty,
        flavorLabel: exact.matchedFlavorLabel,
      );
      return;
    }

    final suggestions = index.searchByName(query, limit: 8);
    if (suggestions.length == 1) {
      _addProductToInvoice(suggestions.first, qty: qty);
      return;
    }
    if (suggestions.isEmpty) {
      _toast.show(
        context,
        message: 'لم يتم العثور على صنف مطابق للكود أو الباركود ($query).',
        tone: WatadToastTone.warning,
      );
      return;
    }
    setState(() => _nameSuggestions = suggestions);
  }

  Future<void> _openAdvancedSearch() async {
    final sup = _selectedSupplier(ref.read(partnersProvider));
    final picked = await showDialog<WatadProduct>(
      context: context,
      builder: (_) => ProductAdvancedSearchDialog(
        supplierName: sup?.nameAr,
        warehouseId: _warehouseId ?? 'wh_1',
      ),
    );
    if (picked != null && mounted) {
      _addProductToInvoice(picked);
    }
  }

  Future<void> _openSupplierCatalog() async {
    final sup = _selectedSupplier(ref.read(partnersProvider));
    final picked = await showDialog<List<PickedPurchaseProduct>>(
      context: context,
      builder: (_) => SupplierCatalogPickerDialog(
        supplierName: sup?.nameAr,
        warehouseId: _warehouseId ?? 'wh_1',
        existingProductIds: {for (final l in _lines) l.productId},
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    for (final item in picked) {
      _addProductToInvoice(
        item.product,
        unitOverride: item.unit,
        qty: item.quantity,
      );
    }
  }

  Future<void> _openMultiPoImport() async {
    final sup = _selectedSupplier(ref.read(partnersProvider));
    if (sup == null) {
      _toast.show(
        context,
        message: 'يرجى اختيار المورد أولاً لعرض أوامر الشراء المفتوحة.',
        tone: WatadToastTone.warning,
      );
      _supplierFocus.requestFocus();
      return;
    }

    final selectedPos = await showDialog<List<PurchaseOrder>>(
      context: context,
      builder: (_) => ImportPurchaseOrdersDialog(
        supplierId: sup.id,
        supplierName: sup.nameAr,
        alreadyImportedPoIds: _linkedPurchaseOrderIds.toSet(),
      ),
    );
    if (selectedPos == null || selectedPos.isEmpty || !mounted) return;

    final products = ref.read(productsProvider).products;
    _pushUndo();
    var importedCount = 0;
    setState(() {
      for (final po in selectedPos) {
        final newLines =
            PurchaseInvoiceEngine.buildDraftLinesFromPurchaseOrder(po, products);
        for (final nl in newLines) {
          _lines.add(nl);
          _rowCtrls[nl.lineId] = _RowControllers(nl);
          importedCount++;
        }
        if (!_linkedPurchaseOrderIds.contains(po.id)) {
          _linkedPurchaseOrderIds.add(po.id);
        }
        if (!_linkedPurchaseOrderCodes.contains(po.code)) {
          _linkedPurchaseOrderCodes.add(po.code);
        }
      }
      _syncPaymentWithNetTotal();
      _isDirty = true;
      _validationError = null;
    });

    _toast.show(
      context,
      message:
          'تم استيراد $importedCount بند من ${selectedPos.length} أمر شراء.',
      tone: WatadToastTone.success,
    );
  }

  ThreeWayMatchReport? _evaluateCurrentThreeWayMatch(
    PurchasingControlSettings settings,
  ) {
    if (_linkedGrnIds.isEmpty &&
        _linkedPurchaseOrderIds.isEmpty &&
        !_lines.any((l) => l.isBackedByGrn || l.sourcePurchaseOrderId != null)) {
      return null;
    }
    final allGrns = ref.read(goodsReceiptsProvider);
    final allPos = ref.read(purchaseOrdersProvider).orders;
    final grnIds = <String>{
      ..._linkedGrnIds,
      for (final l in _lines)
        if (l.sourceGrnId != null) l.sourceGrnId!,
    };
    final poIds = <String>{
      ..._linkedPurchaseOrderIds,
      for (final l in _lines)
        if (l.sourcePurchaseOrderId != null) l.sourcePurchaseOrderId!,
    };
    final linkedGrns =
        allGrns.where((g) => grnIds.contains(g.id)).toList(growable: false);
    final linkedPos =
        allPos.where((p) => poIds.contains(p.id)).toList(growable: false);
    if (linkedGrns.isEmpty && linkedPos.isEmpty) return null;

    return GoodsReceiptEngine.evaluateThreeWayMatch(
      invoice: _buildDraftModel(),
      linkedGrns: linkedGrns,
      linkedPos: linkedPos,
      settings: settings,
    );
  }

  Future<void> _openMultiGrnImport() async {
    final sup = _selectedSupplier(ref.read(partnersProvider));
    if (sup == null) {
      _toast.show(
        context,
        message: 'يرجى اختيار المورد أولاً لعرض سندات التوريد المتاحة.',
        tone: WatadToastTone.warning,
      );
      _supplierFocus.requestFocus();
      return;
    }

    final existingGrnLineIds = <String>{
      for (final l in _lines)
        if (l.sourceGrnLineId != null) l.sourceGrnLineId!,
    };
    final selectedGrns = await showDialog<List<GoodsReceiptNote>>(
      context: context,
      builder: (_) => ImportGrnsDialog(
        supplierId: sup.id,
        supplierName: sup.nameAr,
        alreadyImportedGrnLineIds: existingGrnLineIds,
      ),
    );
    if (selectedGrns == null || selectedGrns.isEmpty || !mounted) return;

    final products = ref.read(productsProvider).products;
    _pushUndo();
    var importedCount = 0;
    setState(() {
      for (final grn in selectedGrns) {
        final newLines =
            GoodsReceiptEngine.buildInvoiceLinesFromGrn(grn, products)
                .where((nl) => !existingGrnLineIds.contains(nl.sourceGrnLineId))
                .toList();
        for (final nl in newLines) {
          _lines.add(nl);
          _rowCtrls[nl.lineId] = _RowControllers(nl);
          importedCount++;
        }
        if (!_linkedGrnIds.contains(grn.id)) _linkedGrnIds.add(grn.id);
        if (!_linkedGrnCodes.contains(grn.code)) _linkedGrnCodes.add(grn.code);
        for (final poId in grn.linkedPurchaseOrderIds) {
          if (!_linkedPurchaseOrderIds.contains(poId)) {
            _linkedPurchaseOrderIds.add(poId);
          }
        }
        for (final poCode in grn.linkedPurchaseOrderCodes) {
          if (!_linkedPurchaseOrderCodes.contains(poCode)) {
            _linkedPurchaseOrderCodes.add(poCode);
          }
        }
      }
      _syncPaymentWithNetTotal();
      _isDirty = true;
      _validationError = null;
    });

    _toast.show(
      context,
      message:
          'تم استيراد $importedCount بند من ${selectedGrns.length} سند توريد.',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _showThreeWayMatchIssuesDialog(ThreeWayMatchReport report) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final colors = ctx.watadColors;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: colors.surface,
            title: Text(
              'تفاصيل المطابقة الثلاثية (${report.overallSeverity.labelAr})',
            ),
            content: SizedBox(
              width: 520,
              child: report.issues.isEmpty
                  ? const Text('جميع البنود مطابقة تماماً لسند التوريد وأمر الشراء.')
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final issue in report.issues)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: issue.severity ==
                                        ThreeWayMatchSeverity.blocked
                                    ? colors.rose.tintBg
                                    : colors.amber.tintBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: issue.severity ==
                                          ThreeWayMatchSeverity.blocked
                                      ? colors.rose.tintBorder
                                      : colors.amber.tintBorder,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${issue.productName} — ${issue.titleAr}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: issue.severity ==
                                              ThreeWayMatchSeverity.blocked
                                          ? colors.rose.primary
                                          : colors.amber.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    issue.detailsAr,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: colors.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openPaperCalculator(int rowIndex) async {
    if (rowIndex < 0 || rowIndex >= _lines.length) return;
    final line = _lines[rowIndex];
    final result = await showDialog<PaperInvoiceCostCalculatorResult>(
      context: context,
      builder: (_) => PaperInvoiceCostCalculatorDialog(
        productName: line.productName,
        unitName: line.unitName,
        conversionFactor: line.conversionFactor,
        initialReceivedQty: line.receivedQty,
        initialBonusQty: line.bonusQty,
        initialUnitNetCost: line.unitNetCost,
        lastNetCostSnapshot: line.lastNetCostSnapshot,
        initialBreakdown: line.paperBreakdown,
      ),
    );
    if (result == null || !mounted) return;

    _pushUndo();
    setState(() {
      final updated = line.copyWith(
        unitNetCost: result.unitNetCost,
        paperBreakdown: result.breakdown,
        receivedQty: result.receivedQty,
        bonusQty: result.bonusQty,
      );
      _lines[rowIndex] = updated;
      _rowCtrls[updated.lineId]?.syncFromLine(updated);
      _syncPaymentWithNetTotal();
      _isDirty = true;
    });
  }

  // ── Draft & Posting Flows ───────────────────────────────────────────────────
  WatadPartner? _selectedSupplier(List<WatadPartner> partners) {
    if (_supplierId == null) return null;
    for (final p in partners) {
      if (p.id == _supplierId) return p;
    }
    return null;
  }

  WatadWarehouse? _selectedWarehouse(List<WatadWarehouse> warehouses) {
    if (_warehouseId == null) return null;
    for (final w in warehouses) {
      if (w.id == _warehouseId) return w;
    }
    return null;
  }

  PurchaseInvoice _buildDraftModel() {
    final partners = ref.read(partnersProvider);
    final warehouses = ref.read(warehousesProvider);
    final sup = _selectedSupplier(partners);
    final wh = _selectedWarehouse(warehouses);

    return PurchaseInvoice(
      id: _activeInvoiceId ?? '',
      sequenceNumber: _sequenceNumber,
      supplierInvoiceNumber: _paperNoCtrl.text.trim().isEmpty
          ? null
          : _paperNoCtrl.text.trim(),
      paperInvoiceTotal: _paperTotalParsed,
      supplierId: sup?.id ?? '',
      supplierCodeSnapshot: sup?.code ?? '',
      supplierNameSnapshot: sup?.nameAr ?? '',
      warehouseId: wh?.id ?? '',
      warehouseNameSnapshot: wh?.name ?? '',
      invoiceDate: _invoiceDate,
      dueDate: _dueDate,
      status: _status,
      headerDiscountType: _headerDiscountType,
      headerDiscountValue: _headerDiscountValue,
      paymentMethod: _paymentMethod,
      paidAmount: _effectivePaidAmount,
      linkedPurchaseOrderIds: _linkedPurchaseOrderIds,
      linkedPurchaseOrderCodes: _linkedPurchaseOrderCodes,
      linkedGrnIds: _linkedGrnIds,
      linkedGrnCodes: _linkedGrnCodes,
      autoGrnCode: _autoGrnCode,
      notes: _notesCtrl.text.trim(),
      lines: _lines,
    );
  }

  void _saveDraft() {
    if (_supplierId == null || _warehouseId == null) {
      setState(() {
        _validationError = 'يرجى تحديد المورد والمخزن المستلم قبل الحفظ.';
      });
      return;
    }
    final saved = ref
        .read(purchaseInvoicesProvider.notifier)
        .saveDraft(_buildDraftModel());
    setState(() {
      _activeInvoiceId = saved.id;
      _sequenceNumber = saved.sequenceNumber;
      _status = saved.status;
      _isDirty = false;
      _validationError = null;
    });
    _toast.show(
      context,
      message: 'تم حفظ المسودة ${saved.code} بنجاح.',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _approveAndPost() async {
    final partners = ref.read(partnersProvider);
    final sup = _selectedSupplier(partners);
    if (sup == null) {
      setState(() => _validationError = 'يرجى اختيار المورد أولاً.');
      _supplierFocus.requestFocus();
      return;
    }
    if (_warehouseId == null) {
      setState(() => _validationError = 'يرجى اختيار المخزن المستلم.');
      return;
    }
    if (_lines.isEmpty) {
      setState(
        () => _validationError = 'يرجى إضافة صنف واحد على الأقل للفاتورة.',
      );
      _quickCodeFocus.requestFocus();
      return;
    }
    for (final l in _lines) {
      if (l.receivedQty <= 0) {
        setState(
          () => _validationError =
              'الكمية المستلمة للصنف "${l.productName}" يجب أن تكون أكبر من صفر.',
        );
        return;
      }
      if (l.unitNetCost < 0) {
        setState(
          () => _validationError =
              'تكلفة الوحدة للصنف "${l.productName}" لا يمكن أن تكون سالبة.',
        );
        return;
      }
    }
    if (_effectivePaidAmount > _netTotal + 0.01) {
      setState(
        () => _validationError =
            'المبلغ المدفوع لا يمكن أن يتجاوز صافي الفاتورة.',
      );
      return;
    }

    // Check Receiving Policy & 3-Way Match before posting
    final settings = ref.read(purchasingControlSettingsProvider);
    if (settings.receivingPolicy == ReceivingPolicy.requireGrnBeforeInvoice &&
        _lines.any((l) => !l.isBackedByGrn)) {
      setState(
        () => _validationError =
            'السياسة الرقابية مفعّلة: لا يمكن اعتماد أصناف بدون سند توريد مخزني مسبق.',
      );
      return;
    }

    final matchReport = _evaluateCurrentThreeWayMatch(settings);
    if (matchReport != null && matchReport.isBlocked) {
      final blocked = matchReport.issues
          .where((i) => i.severity == ThreeWayMatchSeverity.blocked)
          .map((i) => '${i.productName}: ${i.detailsAr}')
          .join(' | ');
      setState(() => _validationError = 'فشل المطابقة الثلاثية: $blocked');
      return;
    }

    var linesToPost = _lines;
    var applyPriceUpdates = false;
    final hasMatchWarnings = matchReport?.hasWarnings ?? false;
    final needsReview = hasMatchWarnings ||
        _lines.any(
          (l) =>
              l.hasSellingPriceChanged ||
              l.isSellingBelowCost ||
              l.hasPriceIncrease,
        );
    if (needsReview) {
      final reviewResult = await showDialog<PostInvoicePriceReviewResult>(
        context: context,
        builder: (_) => PostInvoicePriceReviewDialog(
          lines: _lines,
          threeWayMatchIssues: matchReport?.issues ?? const [],
        ),
      );
      if (reviewResult == null || !mounted) return;
      linesToPost = reviewResult.updatedLines;
      applyPriceUpdates = reviewResult.applySellingPriceUpdates;
    }

    final draft = _buildDraftModel().copyWith(lines: linesToPost);
    final result = ref.read(purchaseInvoicesProvider.notifier).postInvoice(
          draft,
          applySellingPriceUpdates: applyPriceUpdates,
        );
    if (result.error != null) {
      setState(() => _validationError = result.error);
      return;
    }

    final posted = result.posted!;
    setState(() {
      _activeInvoiceId = posted.id;
      _sequenceNumber = posted.sequenceNumber;
      _status = posted.status;
      _autoGrnCode = posted.autoGrnCode;
      _postedAt = posted.postedAt;
      _postedBy = posted.postedBy;
      _paidAmount = posted.paidAmount;
      _paidAmountCtrl.text = posted.paidAmount.toStringAsFixed(2);
      _lines = posted.lines;
      _syncRowControllersMap();
      _isDirty = false;
      _validationError = null;
    });

    _toast.show(
      context,
      message:
          'تم اعتماد الفاتورة ${posted.code} وتحديث المخزن والتكاليف والمورد بنجاح.',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _handleClose() async {
    if (_isDirty && !_isReadOnly) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تعديلات غير محفوظة'),
            content: const Text(
              'يوجد تعديلات غير محفوظة في فاتورة الشراء. هل تريد الإغلاق بدون حفظ؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('البقاء في الفاتورة'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('إغلاق بدون حفظ'),
              ),
            ],
          ),
        ),
      );
      if (discard != true || !mounted) return;
    }
    if (widget.tabId != null) {
      ref.read(workspaceProvider.notifier).closeTab(widget.tabId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final partners = ref.watch(partnersProvider);
    final suppliers =
        partners.where((p) => p.isSupplier && p.isActive).toList();
    final warehouses = ref.watch(warehousesProvider);
    final activeWarehouses = warehouses.where((w) => w.isActive).toList();
    final allProducts = ref.watch(productsProvider).products;
    final units = ref.watch(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final allInvoices = ref.watch(purchaseInvoicesProvider);
    final allOrders = ref.watch(purchaseOrdersProvider).orders;
    final allGrns = ref.watch(goodsReceiptsProvider);
    final controlSettings = ref.watch(purchasingControlSettingsProvider);
    final invoicesNotifier = ref.read(purchaseInvoicesProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final selectedSup = _selectedSupplier(partners);
    final displayCode = _sequenceNumber > 0
        ? PurchaseInvoice.formatCode(_sequenceNumber)
        : invoicesNotifier.peekNextCode();

    final duplicatePaper = (!_isReadOnly && selectedSup != null)
        ? PurchaseInvoiceEngine.findDuplicateSupplierInvoice(
            existingInvoices: allInvoices,
            supplierId: selectedSup.id,
            supplierInvoiceNumber: _paperNoCtrl.text.trim(),
            excludeInvoiceId: _activeInvoiceId,
          )
        : null;

    final openPoCountForSupplier = selectedSup == null
        ? 0
        : allOrders
            .where(
              (po) =>
                  po.supplierId == selectedSup.id &&
                  po.isOpen &&
                  !_linkedPurchaseOrderIds.contains(po.id) &&
                  po.lines.any((l) => l.remainingQty > 0.0001),
            )
            .length;

    final existingGrnLineIds = <String>{
      for (final l in _lines)
        if (l.sourceGrnLineId != null) l.sourceGrnLineId!,
    };
    final pendingGrnCountForSupplier = selectedSup == null
        ? 0
        : allGrns
            .where(
              (g) =>
                  g.supplierId == selectedSup.id &&
                  g.origin == GoodsReceiptOrigin.manualGrn &&
                  g.hasPendingInvoiceQty &&
                  g.lines.any(
                    (l) =>
                        !existingGrnLineIds.contains(l.lineId) &&
                        (l.remainingToInvoiceQty > 0.001 ||
                            l.remainingToInvoiceBonus > 0.001),
                  ),
            )
            .length;
    final threeWayReport = _evaluateCurrentThreeWayMatch(controlSettings);
    final showPolicyStrip = !_isReadOnly &&
        controlSettings.receivingPolicy ==
            ReceivingPolicy.requireGrnBeforeInvoice &&
        (_lines.isEmpty || _lines.any((l) => !l.isBackedByGrn));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox.expand(
        child: Container(
          color: colors.canvas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Zone 1 — Top Sticky Action Header
              _buildTopActionHeader(
                context,
                colors: colors,
                textTheme: textTheme,
                displayCode: displayCode,
                selectedSup: selectedSup,
                threeWayReport: threeWayReport,
                workspace: workspace,
              ),

              if (_isReadOnly) _buildReadOnlyBanner(colors, textTheme),

              if (_validationError != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: colors.rose.tintBg,
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 16,
                        color: colors.rose.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _validationError!,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.rose.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            setState(() => _validationError = null),
                        icon: const Icon(Icons.close, size: 16),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),

              // Zone 2 — Compact Collapsible Invoice Header Card
              _buildHeaderCard(
                context,
                colors: colors,
                textTheme: textTheme,
                suppliers: suppliers,
                selectedSup: selectedSup,
                warehouses: activeWarehouses,
                duplicatePaper: duplicatePaper,
              ),

              if (showPolicyStrip)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: colors.amber.tintBg.withValues(alpha: 0.55),
                    border: Border(
                      bottom: BorderSide(color: colors.amber.tintBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.policy_outlined,
                        size: 16,
                        color: colors.amber.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'السياسة الرقابية مفعّلة: يجب استيراد سند توريد مخزني قبل الاعتماد — اضغط «استيراد سندات التوريد»',
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.amber.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Zone 3 — Rocket-Speed Item Entry & Multi-PO Pull Toolbar
              if (!_isReadOnly)
                _buildQuickEntryToolbar(
                  context,
                  colors: colors,
                  textTheme: textTheme,
                  units: units,
                  openPoCount: openPoCountForSupplier,
                  pendingGrnCount: pendingGrnCountForSupplier,
                  workspace: workspace,
                ),

              // Zone 4 — Expanded Lines Spreadsheet Grid
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: RepaintBoundary(
                    child: _buildLinesGrid(
                      context,
                      colors: colors,
                      textTheme: textTheme,
                      allProducts: allProducts,
                      unitNames: unitNames,
                    ),
                  ),
                ),
              ),

              // Zone 5 — Pinned Full-Width Bottom Financial Summary Footer
              _buildBottomSummaryFooter(
                context,
                colors: colors,
                textTheme: textTheme,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Zone 1 Builder ──────────────────────────────────────────────────────────
  Widget _buildTopActionHeader(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
    required String displayCode,
    required WatadPartner? selectedSup,
    required ThreeWayMatchReport? threeWayReport,
    required WorkspaceNotifier workspace,
  }) {
    final allGrnBacked =
        _lines.isNotEmpty && _lines.every((l) => l.isBackedByGrn);
    final activeInvoice = _activeInvoiceId == null
        ? null
        : ref
            .watch(purchaseInvoicesProvider)
            .cast<PurchaseInvoice?>()
            .firstWhere((e) => e?.id == _activeInvoiceId, orElse: () => null);
    final statusPalette = switch (_status) {
      PurchaseInvoiceStatus.draft => colors.teal,
      PurchaseInvoiceStatus.posted => colors.emerald,
      PurchaseInvoiceStatus.cancelled => colors.rose,
    };

    return Container(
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
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AuditTagPill(
                label: displayCode,
                palette: colors.indigo,
                fontSize: 12.5,
              ),
              AuditTagPill(
                label: _status.labelAr,
                palette: statusPalette,
              ),
              AuditTagPill(
                label: allGrnBacked
                    ? 'مربوط بسند توريد (لن يُكرر رصيد المخزن)'
                    : (_autoGrnCode != null
                        ? 'توريد تلقائي $_autoGrnCode'
                        : 'توريد تلقائي عند الحفظ'),
                palette: allGrnBacked ? colors.emerald : colors.teal,
                icon: Icons.inventory_2_outlined,
              ),
              for (var i = 0; i < _linkedGrnIds.length; i++)
                InkWell(
                  onTap: () => workspace.openGoodsReceiptEditorTab(
                    grnId: _linkedGrnIds[i],
                  ),
                  splashFactory: NoSplash.splashFactory,
                  borderRadius: BorderRadius.circular(5),
                  child: AuditTagPill(
                    label: i < _linkedGrnCodes.length
                        ? 'محوّل من سند التوريد ${_linkedGrnCodes[i]}'
                        : 'سند توريد مرتبط',
                    palette: colors.teal,
                    icon: Icons.open_in_new_rounded,
                  ),
                ),
              for (var i = 0; i < _linkedPurchaseOrderIds.length; i++)
                InkWell(
                  onTap: () => workspace.openPurchaseOrderEditorTab(
                    orderId: _linkedPurchaseOrderIds[i],
                  ),
                  splashFactory: NoSplash.splashFactory,
                  borderRadius: BorderRadius.circular(5),
                  child: AuditTagPill(
                    label: i < _linkedPurchaseOrderCodes.length
                        ? 'محوّل من ${_linkedPurchaseOrderCodes[i]}'
                        : 'أمر شراء مرتبط',
                    palette: colors.blue,
                    icon: Icons.open_in_new_rounded,
                  ),
                ),
              if (activeInvoice != null &&
                  activeInvoice.linkedReturnIds.isNotEmpty)
                for (var i = 0;
                    i < activeInvoice.linkedReturnIds.length;
                    i++)
                  InkWell(
                    onTap: () => workspace.openPurchaseReturnEditorTab(
                      returnId: activeInvoice.linkedReturnIds[i],
                      titleOverride: i < activeInvoice.linkedReturnCodes.length
                          ? 'مرتجع ${activeInvoice.linkedReturnCodes[i]}'
                          : 'مرتجع مورد',
                    ),
                    splashFactory: NoSplash.splashFactory,
                    borderRadius: BorderRadius.circular(5),
                    child: AuditTagPill(
                      label: i < activeInvoice.linkedReturnCodes.length
                          ? 'مرتجع ${activeInvoice.linkedReturnCodes[i]}'
                          : 'مرتجع مورد',
                      palette: colors.amber,
                      icon: Icons.assignment_return_outlined,
                    ),
                  ),
              if (threeWayReport != null)
                InkWell(
                  onTap: () => _showThreeWayMatchIssuesDialog(threeWayReport),
                  splashFactory: NoSplash.splashFactory,
                  borderRadius: BorderRadius.circular(5),
                  child: AuditTagPill(
                    label: switch (threeWayReport.overallSeverity) {
                      ThreeWayMatchSeverity.matched => 'مطابقة ثلاثية ✓',
                      ThreeWayMatchSeverity.warning =>
                        'تنبيه مطابقة (${threeWayReport.issues.length})',
                      ThreeWayMatchSeverity.blocked =>
                        'تجاوز المستلم بالباب (موقوف)',
                    },
                    palette: switch (threeWayReport.overallSeverity) {
                      ThreeWayMatchSeverity.matched => colors.emerald,
                      ThreeWayMatchSeverity.warning => colors.amber,
                      ThreeWayMatchSeverity.blocked => colors.rose,
                    },
                    icon: threeWayReport.isBlocked
                        ? Icons.gpp_bad_outlined
                        : Icons.verified_outlined,
                  ),
                ),
              if (_isDirty && !_isReadOnly)
                AuditTagPill(
                  label: 'تعديلات غير محفوظة',
                  palette: colors.amber,
                ),
              if (!_isReadOnly) ...[
                IconButton(
                  onPressed: _undoStack.isEmpty ? null : _undo,
                  tooltip: 'تراجع (Ctrl+Z)',
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  onPressed: _redoStack.isEmpty ? null : _redo,
                  tooltip: 'إعادة (Ctrl+Y)',
                  icon: const Icon(Icons.redo_rounded, size: 18),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_activeInvoiceId != null && _activeInvoiceId!.isNotEmpty)
                WatadAuditHistoryButton(
                  module: AuditModule.purchasing,
                  entityType: 'purchase_invoice',
                  entityId: _activeInvoiceId!,
                  entityCode: displayCode,
                  entityTitle:
                      'فاتورة شراء $displayCode${selectedSup != null ? " - ${selectedSup.nameAr}" : ""}',
                ),
              if (_lines.isNotEmpty &&
                  (_isReadOnly ||
                      (_activeInvoiceId != null &&
                          _activeInvoiceId!.isNotEmpty)))
                SizedBox(
                  height: 34,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final inv = activeInvoice ?? _buildDraftModel();
                      final allProds = ref.read(productsProvider).products;
                      final res = ref
                          .read(printQueueProvider.notifier)
                          .loadFromPurchaseInvoice(
                            inv,
                            allProds,
                            onlyPriceChanged: true,
                          );
                      _toast.show(
                        context,
                        message: res.priceChangesOnly
                            ? 'تم تحميل ${res.count} صنف بتعديل سعر إلى مركز الطباعة'
                            : 'تم تحميل ${res.count} صنف من الفاتورة إلى مركز الطباعة',
                        tone: WatadToastTone.info,
                      );
                      workspace.openPrintStudioTab();
                    },
                    icon: const Icon(Icons.print_outlined, size: 15),
                    label: const Text('طباعة تيكت تغيير الأسعار'),
                  ),
                ),
              if (_isReadOnly &&
                  activeInvoice != null &&
                  activeInvoice.status == PurchaseInvoiceStatus.posted &&
                  activeInvoice.hasReturnableLines)
                SizedBox(
                  height: 34,
                  child: OutlinedButton.icon(
                    onPressed: () => workspace.openPurchaseReturnEditorTab(
                      sourceInvoiceId: activeInvoice.id,
                      titleOverride: 'مرتجع ${activeInvoice.code}',
                    ),
                    icon: Icon(
                      Icons.assignment_return_outlined,
                      size: 16,
                      color: colors.amber.primary,
                    ),
                    label: const Text('عمل مرتجع للمورد'),
                  ),
                ),
              if (!_isReadOnly) ...[
                SizedBox(
                  height: 34,
                  child: OutlinedButton.icon(
                    onPressed: _saveDraft,
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: const Text('حفظ مؤقت (Ctrl+S)'),
                  ),
                ),
                SizedBox(
                  height: 34,
                  child: FilledButton.icon(
                    onPressed: _approveAndPost,
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('حفظ واعتماد (Ctrl+Enter)'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.emerald.primary,
                      foregroundColor: Colors.white,
                      splashFactory: NoSplash.splashFactory,
                    ),
                  ),
                ),
              ] else if (_status == PurchaseInvoiceStatus.posted &&
                  _remainingDue > 0.01 &&
                  _activeInvoiceId != null) ...[
                SizedBox(
                  height: 34,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final inv = ref
                          .read(purchaseInvoicesProvider.notifier)
                          .byId(_activeInvoiceId!);
                      if (inv == null) return;
                      await showDialog<bool>(
                        context: context,
                        builder: (_) =>
                            RecordInvoicePaymentDialog(invoice: inv),
                      );
                      final refreshed = ref
                          .read(purchaseInvoicesProvider.notifier)
                          .byId(_activeInvoiceId!);
                      if (refreshed != null && mounted) {
                        setState(() {
                          _paidAmount = refreshed.paidAmount;
                          _paidAmountCtrl.text =
                              refreshed.paidAmount.toStringAsFixed(2);
                        });
                      }
                    },
                    icon: const Icon(Icons.payments_outlined, size: 16),
                    label: const Text('تسجيل دفعة سداد'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.emerald.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
              if (widget.tabId != null)
                SizedBox(
                  height: 34,
                  child: TextButton.icon(
                    onPressed: _handleClose,
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('إغلاق'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyBanner(WatadColors colors, TextTheme textTheme) {
    final isCancelled = _status == PurchaseInvoiceStatus.cancelled;
    final palette = isCancelled ? colors.rose : colors.emerald;
    final postedStr = _postedAt != null
        ? '${_postedAt!.year}-${_postedAt!.month.toString().padLeft(2, '0')}-${_postedAt!.day.toString().padLeft(2, '0')}'
        : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: palette.tintBg.withValues(alpha: 0.55),
        border: Border(bottom: BorderSide(color: palette.tintBorder)),
      ),
      child: Row(
        children: [
          Icon(
            isCancelled ? Icons.cancel_outlined : Icons.verified_outlined,
            size: 16,
            color: palette.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isCancelled
                  ? 'فاتورة ملغاة: ${_cancellationReason ?? ""}'
                  : 'فاتورة معتمدة للعرض فقط • توريد مخزني: ${_autoGrnCode ?? "—"} • اعتمدت بواسطة ${_postedBy ?? "—"} ($postedStr)',
              style: textTheme.labelMedium?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Zone 2 Builder ──────────────────────────────────────────────────────────
  Widget _buildHeaderCard(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
    required List<WatadPartner> suppliers,
    required WatadPartner? selectedSup,
    required List<WatadWarehouse> warehouses,
    required PurchaseInvoice? duplicatePaper,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!_isHeaderExpanded) ...[
                Expanded(
                  child: Text(
                    'المورد: ${selectedSup?.nameAr ?? "غير محدد"}  •  المخزن: ${warehouses.where((w) => w.id == _warehouseId).map((w) => w.name).firstOrNull ?? "—"}  •  السداد: ${_paymentMethod == PurchasePaymentMethod.cash ? "نقدي" : "آجل"}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ] else
                Text(
                  'بيانات الفاتورة والتوريد',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
              const Spacer(),
              InkWell(
                onTap: () =>
                    setState(() => _isHeaderExpanded = !_isHeaderExpanded),
                splashFactory: NoSplash.splashFactory,
                borderRadius: BorderRadius.circular(5),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isHeaderExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 16,
                        color: colors.blue.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _isHeaderExpanded
                            ? 'إخفاء بيانات الفاتورة'
                            : 'إظهار بيانات الفاتورة',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.blue.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_isHeaderExpanded) ...[
            const SizedBox(height: 8),
            // Row 1
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Supplier F1 Field (Name & numeric code ONLY)
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WatadSupplierPickerField(
                        selectedSupplierId: _supplierId,
                        initialDisplayText: _supplierSearchCtrl.text,
                        focusNode: _supplierFocus,
                        readOnly: _isReadOnly,
                        onSupplierSelected: _selectSupplier,
                        onCleared: () {
                          setState(() {
                            _supplierId = null;
                            _supplierSearchCtrl.clear();
                            _isDirty = true;
                          });
                        },
                      ),
                      if (selectedSup != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'رصيد المورد: ${WatadProduct.formatNumber(selectedSup.payableBalance)} ج.م · مشتريات الشهر: ${WatadProduct.formatNumber(selectedSup.performance.monthlyPurchases)} ج.م',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Invoice Date + Due Date (only when آجل)
                Expanded(
                  flex: 2,
                  child: Row(
                    children: [
                      Expanded(
                        child: _DateFieldBox(
                          label: 'تاريخ الفاتورة *',
                          date: _invoiceDate,
                          readOnly: _isReadOnly,
                          onPicked: (d) => setState(() {
                            _invoiceDate = d;
                            _isDirty = true;
                          }),
                        ),
                      ),
                      if (_paymentMethod == PurchasePaymentMethod.credit) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DateFieldBox(
                            label: 'تاريخ الاستحقاق',
                            date: _dueDate,
                            readOnly: _isReadOnly,
                            onPicked: (d) => setState(() {
                              _dueDate = d;
                              _isDirty = true;
                            }),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Row 2
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: WatadDropdownField<String?>(
                    label: 'المخزن المستلم *',
                    value: _warehouseId,
                    items: [
                      for (final w in warehouses)
                        DropdownMenuItem<String?>(
                          value: w.id,
                          child: Text(w.name),
                        ),
                    ],
                    onChanged: _isReadOnly
                        ? null
                        : (v) => setState(() {
                              _warehouseId = v;
                              _isDirty = true;
                            }),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 2,
                  child: WatadDropdownField<PurchasePaymentMethod>(
                    label: 'طريقة السداد',
                    value: _paymentMethod == PurchasePaymentMethod.cash
                        ? PurchasePaymentMethod.cash
                        : PurchasePaymentMethod.credit,
                    items: const [
                      DropdownMenuItem(
                        value: PurchasePaymentMethod.credit,
                        child: Text('آجل'),
                      ),
                      DropdownMenuItem(
                        value: PurchasePaymentMethod.cash,
                        child: Text('نقدي'),
                      ),
                    ],
                    onChanged: _isReadOnly
                        ? null
                        : (v) {
                            if (v == null) return;
                            setState(() {
                              _paymentMethod = v;
                              _syncPaymentWithNetTotal();
                              _isDirty = true;
                            });
                          },
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 3,
                  child: WatadTextField(
                    controller: _notesCtrl,
                    readOnly: _isReadOnly,
                    label: 'ملحوظة',
                    hintText: 'ملاحظات التوريد أو السداد...',
                    onChanged: (_) => setState(() => _isDirty = true),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _selectSupplier(WatadPartner sup) {
    setState(() {
      _supplierId = sup.id;
      _supplierSearchCtrl.text = sup.nameAr;
      if (sup.paymentDays > 0 &&
          (_paymentMethod == PurchasePaymentMethod.credit ||
              _paymentMethod == PurchasePaymentMethod.partialCash)) {
        _dueDate = _invoiceDate.add(Duration(days: sup.paymentDays));
      }
      _isDirty = true;
      _validationError = null;
    });
    _paperNoFocus.requestFocus();
  }

  // ── Zone 3 Builder ──────────────────────────────────────────────────────────
  Widget _buildQuickEntryToolbar(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
    required List<WatadUnit> units,
    required int openPoCount,
    required int pendingGrnCount,
    required WorkspaceNotifier workspace,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Start: F2 Direct Code/Barcode Entry
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: WatadTextField(
                      controller: _quickCodeCtrl,
                      focusNode: _quickCodeFocus,
                      hintText: 'باركود أو كود الصنف... (F2)',
                      prefixIcon: Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 16,
                        color: colors.indigo.primary,
                      ),
                      onChanged: (v) {
                        _suggestDebounce?.cancel();
                        final q = v.trim();
                        if (q.isEmpty) {
                          setState(() => _nameSuggestions = const []);
                          return;
                        }
                        _suggestDebounce = Timer(
                          const Duration(milliseconds: 140),
                          () {
                            if (!mounted) return;
                            final index = ProductFastIndex.fromProducts(
                              ref.read(productsProvider).products,
                            );
                            if (index.lookupExact(q) != null) {
                              setState(() => _nameSuggestions = const []);
                            } else {
                              setState(
                                () => _nameSuggestions =
                                    index.searchByName(q, limit: 8),
                              );
                            }
                          },
                        );
                      },
                      onSubmitted: (_) => _handleQuickEntrySubmit(),
                    ),
                  ),
                  SizedBox(
                    width: 84,
                    child: WatadTextField(
                      controller: _quickQtyCtrl,
                      focusNode: _quickQtyFocus,
                      hintText: 'الكمية',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onSubmitted: (_) => _handleQuickEntrySubmit(),
                    ),
                  ),
                  Container(
                    width: 118,
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: colors.canvas,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: colors.borderStrong),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: _quickSelectedUnitId,
                        isExpanded: true,
                        isDense: true,
                        style: TextStyle(fontSize: 12, color: colors.textPrimary),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('وحدة الشراء'),
                          ),
                          for (final u in units)
                            DropdownMenuItem<String?>(
                              value: u.id,
                              child: Text(u.nameAr),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _quickSelectedUnitId = v),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      onPressed: _handleQuickEntrySubmit,
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('إضافة'),
                    ),
                  ),
                ],
              ),

              // End: Power Actions
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    height: 34,
                    child: FilledButton.tonalIcon(
                      onPressed: _openMultiGrnImport,
                      icon: const Icon(
                        Icons.inventory_2_outlined,
                        size: 16,
                      ),
                      label: Text('استيراد سندات التوريد ($pendingGrnCount)'),
                    ),
                  ),
                  SizedBox(
                    height: 34,
                    child: FilledButton.tonalIcon(
                      onPressed: _openMultiPoImport,
                      icon: const Icon(
                        Icons.playlist_add_check_rounded,
                        size: 16,
                      ),
                      label: Text('استيراد من أوامر الشراء ($openPoCount)'),
                    ),
                  ),
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: _openAdvancedSearch,
                      icon: const Icon(Icons.search_rounded, size: 15),
                      label: const Text('بحث متقدم (F3)'),
                    ),
                  ),
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: _openSupplierCatalog,
                      icon: const Icon(Icons.inventory_2_outlined, size: 15),
                      label: const Text('كتالوج المورد'),
                    ),
                  ),
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: () => workspace.openProductEditorTab(),
                      icon: const Icon(Icons.add_box_outlined, size: 15),
                      label: const Text('+ صنف جديد'),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Capped 8-item live suggestion strip
          if (_nameSuggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.canvas,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.borderStrong),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in _nameSuggestions)
                    ActionChip(
                      label: Text(
                        '${p.nameAr} (${p.itemCode})',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () => _addProductToInvoice(
                        p,
                        qty: math.max(
                          0.001,
                          double.tryParse(_quickQtyCtrl.text.trim()) ?? 1,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Zone 4 Builder (Lines Spreadsheet Grid) ─────────────────────────────────
  Widget _buildLinesGrid(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
    required List<WatadProduct> allProducts,
    required Map<String, String> unitNames,
  }) {
    if (_lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 42,
              color: colors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              'لا توجد أصناف في الفاتورة بعد',
              style: textTheme.titleSmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'امسح الباركود في شريط الإدخال (F2) أو استورد من أوامر الشراء المفتوحة',
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      );
    }

    final productById = {for (final p in allProducts) p.id: p};

    return LayoutBuilder(
      builder: (context, constraints) {
        const minGridWidth = 1180.0;
        final gridWidth = constraints.maxWidth > minGridWidth
            ? constraints.maxWidth
            : minGridWidth;

        return Scrollbar(
          controller: _gridHorizontalCtrl,
          thumbVisibility: constraints.maxWidth < minGridWidth,
          child: SingleChildScrollView(
            controller: _gridHorizontalCtrl,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: gridWidth,
              child: Column(
                children: [
                  // Sticky Column Headers
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: colors.tableHeader,
                      border: Border(bottom: BorderSide(color: colors.border)),
                    ),
                    child: const Row(
                      children: [
                        _GridHeaderCell('#', width: 42),
                        _GridHeaderCell('الصنف والكود', flex: 3),
                        _GridHeaderCell('الوحدة', width: 112),
                        _GridHeaderCell('الكمية', width: 78),
                        _GridHeaderCell('بونص', width: 70),
                        _GridHeaderCell('تكلفة الوحدة (صافي)', width: 158),
                        _GridHeaderCell('صافي القطعة', width: 92),
                        _GridHeaderCell('سعر البيع', width: 88),
                        _GridHeaderCell('هامش الربح', width: 102),
                        _GridHeaderCell('الصلاحية', width: 96),
                        _GridHeaderCell('الإجمالي', width: 108),
                        _GridHeaderCell('إجراء', width: 64),
                      ],
                    ),
                  ),

                  // Rows
                  Expanded(
                    child: ListView.builder(
                      controller: _gridVerticalCtrl,
                      itemCount: _lines.length,
                      itemBuilder: (context, idx) {
                        final line = _lines[idx];
                        final product = productById[line.productId];
                        final ctrl = _rowCtrls[line.lineId]!;
                        return _buildLineRow(
                          context,
                          idx: idx,
                          line: line,
                          product: product,
                          ctrl: ctrl,
                          colors: colors,
                          unitNames: unitNames,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLineRow(
    BuildContext context, {
    required int idx,
    required PurchaseInvoiceLine line,
    required WatadProduct? product,
    required _RowControllers ctrl,
    required WatadColors colors,
    required Map<String, String> unitNames,
  }) {
    final whStock = product == null
        ? 0.0
        : product.warehouseStocks
            .where((w) => w.warehouseId == _warehouseId)
            .fold(0.0, (s, w) => s + w.currentQty);
    final belowCost = line.isSellingBelowCost;
    final marginColor = belowCost
        ? colors.rose.primary
        : (line.profitMarginPercent < 10
            ? colors.amber.primary
            : colors.emerald.primary);
    final tracksExpiryUnset =
        (product?.trackExpiry ?? false) && line.expiryDate == null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: idx.isEven ? colors.surface : colors.tableRowAlt,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          // #
          SizedBox(
            width: 42,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${idx + 1}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (line.sourcePurchaseOrderCode != null)
                  Tooltip(
                    message: 'من ${line.sourcePurchaseOrderCode}',
                    child: AuditTagPill(
                      label: 'PO',
                      palette: colors.blue,
                      fontSize: 9.5,
                    ),
                  ),
              ],
            ),
          ),

          // Product & Code
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: line.productName,
                    child: Text(
                      line.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        line.productCode,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'رصيد: ${whStock.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.teal.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // UOM
          SizedBox(
            width: 112,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: product == null || _isReadOnly
                  ? Text(
                      line.unitName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    )
                  : DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: product.units.any((u) => u.unitId == line.unitId)
                            ? line.unitId
                            : product.units.first.unitId,
                        isExpanded: true,
                        isDense: true,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.textPrimary,
                        ),
                        items: [
                          for (final u in product.units)
                            DropdownMenuItem(
                              value: u.unitId,
                              child: Text(
                                u.conversionFactor > 1
                                    ? '${unitNames[u.unitId] ?? u.unitId}×${u.conversionFactor.toInt()}'
                                    : (unitNames[u.unitId] ?? u.unitId),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (newUnitId) {
                          if (newUnitId == null) return;
                          final newUnit = product.units.firstWhere(
                            (u) => u.unitId == newUnitId,
                          );
                          final ratio = line.conversionFactor > 0
                              ? newUnit.conversionFactor / line.conversionFactor
                              : 1.0;
                          final uName = unitNames[newUnit.unitId] ?? 'وحدة';
                          final label = newUnit.conversionFactor > 1
                              ? '$uName × ${newUnit.conversionFactor.toInt()}'
                              : uName;
                          _pushUndo();
                          setState(() {
                            final updated = line.copyWith(
                              unitId: newUnit.unitId,
                              unitName: label,
                              conversionFactor: newUnit.conversionFactor,
                              unitNetCost: line.unitNetCost * ratio,
                              lastNetCostSnapshot:
                                  line.lastNetCostSnapshot * ratio,
                            );
                            _lines[idx] = updated;
                            ctrl.syncFromLine(updated);
                            _syncPaymentWithNetTotal();
                            _isDirty = true;
                          });
                        },
                      ),
                    ),
            ),
          ),

          // Qty
          _buildCellInput(
            width: 78,
            controller: ctrl.qtyCtrl,
            focusNode: ctrl.qtyFocus,
            rowIndex: idx,
            colIndex: 1,
            readOnly: _isReadOnly,
            onChanged: (v) {
              final parsed = double.tryParse(v.trim());
              if (parsed == null) return;
              setState(() {
                _lines[idx] = _lines[idx].copyWith(receivedQty: parsed);
                _syncPaymentWithNetTotal();
                _isDirty = true;
              });
            },
          ),

          // Bonus
          _buildCellInput(
            width: 70,
            controller: ctrl.bonusCtrl,
            focusNode: ctrl.bonusFocus,
            rowIndex: idx,
            colIndex: 2,
            readOnly: _isReadOnly,
            fillColor: line.bonusQty > 0 ? colors.teal.tintBg : null,
            onChanged: (v) {
              final parsed = double.tryParse(v.trim()) ?? 0;
              setState(() {
                _lines[idx] = _lines[idx].copyWith(bonusQty: math.max(0, parsed));
                _isDirty = true;
              });
            },
          ),

          // Unit Net Cost + Calculator Micro-Button + Variance
          SizedBox(
            width: 158,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildCellInput(
                          width: null,
                          controller: ctrl.costCtrl,
                          focusNode: ctrl.costFocus,
                          rowIndex: idx,
                          colIndex: 3,
                          readOnly: _isReadOnly,
                          onChanged: (v) {
                            final parsed = double.tryParse(v.trim());
                            if (parsed == null) return;
                            setState(() {
                              _lines[idx] = _lines[idx].copyWith(
                                unitNetCost: math.max(0, parsed),
                                clearPaperBreakdown: true,
                              );
                              _syncPaymentWithNetTotal();
                              _isDirty = true;
                            });
                          },
                        ),
                      ),
                      if (!_isReadOnly)
                        Tooltip(
                          message: 'حاسبة صافي التكلفة من الورقة (F4)',
                          child: InkWell(
                            onTap: () => _openPaperCalculator(idx),
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              width: 28,
                              height: 30,
                              decoration: BoxDecoration(
                                color: line.paperBreakdown != null
                                    ? colors.blue.tintBg
                                    : colors.canvas,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: line.paperBreakdown != null
                                      ? colors.blue.tintBorder
                                      : colors.borderStrong,
                                ),
                              ),
                              child: Icon(
                                Icons.calculate_outlined,
                                size: 15,
                                color: line.paperBreakdown != null
                                    ? colors.blue.primary
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (line.costVariancePercent != null &&
                      line.costVariancePercent!.abs() > 0.5)
                    Text(
                      '${line.costVariancePercent! > 0 ? "+" : ""}${line.costVariancePercent!.toStringAsFixed(1)}% عن السابق',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: line.hasPriceIncrease
                            ? colors.rose.primary
                            : colors.emerald.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Effective Piece Net Cost
          SizedBox(
            width: 92,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Text(
                '${WatadProduct.formatNumber(line.effectivePieceNetCost)} ج.م',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),

          // Selling Price
          _buildCellInput(
            width: 88,
            controller: ctrl.sellCtrl,
            focusNode: ctrl.sellFocus,
            rowIndex: idx,
            colIndex: 4,
            readOnly: _isReadOnly,
            fillColor: line.hasSellingPriceChanged ? colors.blue.tintBg : null,
            onChanged: (v) {
              final parsed = double.tryParse(v.trim());
              if (parsed == null) return;
              setState(() {
                _lines[idx] = _lines[idx].copyWith(
                  sellingPrice: math.max(0, parsed),
                );
                _isDirty = true;
              });
            },
          ),

          // Margin %
          SizedBox(
            width: 102,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${line.profitMarginPercent.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: marginColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    belowCost
                        ? 'خسارة!'
                        : '+${WatadProduct.formatNumber(line.pieceProfit)} ج.م',
                    style: TextStyle(
                      fontSize: 10,
                      color: marginColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expiry Date Pill
          SizedBox(
            width: 96,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: InkWell(
                onTap: _isReadOnly
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: line.expiryDate ??
                              DateTime.now().add(const Duration(days: 90)),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 3650),
                          ),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _lines[idx] =
                                _lines[idx].copyWith(expiryDate: picked);
                            _isDirty = true;
                          });
                        }
                      },
                borderRadius: BorderRadius.circular(5),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tracksExpiryUnset
                        ? colors.amber.tintBg
                        : (line.expiryDate != null
                            ? colors.emerald.tintBg
                            : colors.canvas),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: tracksExpiryUnset
                          ? colors.amber.tintBorder
                          : (line.expiryDate != null
                              ? colors.emerald.tintBorder
                              : colors.border),
                    ),
                  ),
                  child: Text(
                    line.expiryDate == null
                        ? 'اختياري'
                        : '${line.expiryDate!.day.toString().padLeft(2, '0')}/${line.expiryDate!.month.toString().padLeft(2, '0')}/${line.expiryDate!.year}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tracksExpiryUnset
                          ? colors.amber.primary
                          : (line.expiryDate != null
                              ? colors.emerald.primary
                              : colors.textMuted),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Line Total
          SizedBox(
            width: 108,
            child: Text(
              '${WatadProduct.formatNumber(line.lineNetTotal)} ج.م',
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),

          // Row Actions
          SizedBox(
            width: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!_isReadOnly)
                  IconButton(
                    onPressed: () {
                      _pushUndo();
                      setState(() {
                        final removed = _lines.removeAt(idx);
                        _rowCtrls.remove(removed.lineId)?.dispose();
                        _syncPaymentWithNetTotal();
                        _isDirty = true;
                      });
                    },
                    tooltip: 'حذف السطر (Ctrl+Delete)',
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: colors.rose.primary,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCellInput({
    required double? width,
    required TextEditingController controller,
    required FocusNode focusNode,
    required int rowIndex,
    required int colIndex,
    required bool readOnly,
    required ValueChanged<String> onChanged,
    Color? fillColor,
  }) {
    final colors = context.watadColors;
    final field = SizedBox(
      height: 30,
      child: Focus(
        onFocusChange: (hasFocus) {
          if (hasFocus) {
            _focusedRowIndex = rowIndex;
            controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: controller.text.length,
            );
          }
        },
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.arrowDown &&
              rowIndex + 1 < _lines.length) {
            final nextCtrl = _rowCtrls[_lines[rowIndex + 1].lineId];
            nextCtrl?.cellNodes[colIndex].requestFocus();
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.arrowUp && rowIndex > 0) {
            final prevCtrl = _rowCtrls[_lines[rowIndex - 1].lineId];
            prevCtrl?.cellNodes[colIndex].requestFocus();
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.delete &&
              HardwareKeyboard.instance.isControlPressed &&
              !readOnly) {
            _pushUndo();
            setState(() {
              final removed = _lines.removeAt(rowIndex);
              _rowCtrls.remove(removed.lineId)?.dispose();
              _syncPaymentWithNetTotal();
              _isDirty = true;
            });
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          readOnly: readOnly,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
            fontSize: 12,
            color: colors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: fillColor ?? colors.canvas,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(5),
              borderSide: BorderSide(color: colors.borderStrong),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(5),
              borderSide: BorderSide(color: colors.borderStrong),
            ),
          ),
          onChanged: onChanged,
          onSubmitted: (_) {
            if (colIndex + 1 <= 4) {
              _rowCtrls[_lines[rowIndex].lineId]
                  ?.cellNodes[colIndex + 1]
                  .requestFocus();
            } else if (rowIndex + 1 < _lines.length) {
              _rowCtrls[_lines[rowIndex + 1].lineId]
                  ?.cellNodes[1]
                  .requestFocus();
            } else {
              _quickCodeFocus.requestFocus();
            }
          },
        ),
      ),
    );

    if (width == null) return field;
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: field,
      ),
    );
  }

  // ── Zone 5 Builder (Pinned Full-Width Footer) ───────────────────────────────
  Widget _buildBottomSummaryFooter(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
  }) {
    final totalUnits = _lines.fold(0.0, (s, l) => s + l.receivedQty);
    final totalBonus = _lines.fold(0.0, (s, l) => s + l.bonusQty);
    final belowCostCount = _lines.where((l) => l.isSellingBelowCost).length;
    final priceAlertCount = _lines.where((l) => l.hasPriceIncrease).length;

    final screenWidth = MediaQuery.sizeOf(context).width;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderStrong)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Start counters & shortcut hints
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AuditTagPill(
                label: 'البنود: ${_lines.length}',
                palette: colors.blue,
              ),
              AuditTagPill(
                label:
                    'المستلم: ${totalUnits.toStringAsFixed(totalUnits % 1 == 0 ? 0 : 1)}',
                palette: colors.indigo,
              ),
              if (totalBonus > 0)
                AuditTagPill(
                  label: 'البونص: +${totalBonus.toStringAsFixed(0)}',
                  palette: colors.teal,
                ),
              if (priceAlertCount > 0)
                AuditTagPill(
                  label: 'زيادة تكلفة: $priceAlertCount',
                  palette: colors.amber,
                ),
              if (belowCostCount > 0)
                AuditTagPill(
                  label: 'أقل من التكلفة: $belowCostCount',
                  palette: colors.rose,
                ),
              if (screenWidth >= 1400)
                Text(
                  'F1 المورد • F2 الصنف • F3 بحث • F4 حاسبة الورقة • Ctrl+Enter اعتماد',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.textMuted,
                  ),
                ),
            ],
          ),

          // End financial summary + unified discount
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'خصم الفاتورة:',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  WatadUnifiedDiscountField(
                    controller: _discountCtrl,
                    discountType: _headerDiscountType,
                    readOnly: _isReadOnly,
                    onTypeChanged: (t) {
                      _pushUndo();
                      setState(() {
                        _headerDiscountType = t;
                        _syncPaymentWithNetTotal();
                        _isDirty = true;
                      });
                    },
                    onValueChanged: (v) {
                      setState(() {
                        _headerDiscountValue = math.max(
                          0.0,
                          double.tryParse(v.trim()) ?? 0,
                        );
                        _syncPaymentWithNetTotal();
                        _isDirty = true;
                      });
                    },
                  ),
                ],
              ),
              _FooterStatPill(
                label: 'قبل الخصم',
                value: '${WatadProduct.formatNumber(_linesSubtotal)} ج.م',
              ),
              if (_headerDiscountAmount > 0)
                _FooterStatPill(
                  label: 'الخصم',
                  value:
                      '-${WatadProduct.formatNumber(_headerDiscountAmount)} ج.م',
                  valueColor: colors.teal.primary,
                ),
              _FooterStatPill(
                label: 'المدفوع / المتبقي',
                value:
                    '${WatadProduct.formatNumber(_effectivePaidAmount)} / ${WatadProduct.formatNumber(_remainingDue)}',
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.emerald.tintBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.emerald.tintBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'الإجمالي الصافي: ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.emerald.primary,
                      ),
                    ),
                    Text(
                      '${WatadProduct.formatNumber(_netTotal)} ج.م',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: colors.emerald.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DateFieldBox extends StatelessWidget {
  const _DateFieldBox({
    required this.label,
    required this.date,
    required this.readOnly,
    required this.onPicked,
  });

  final String label;
  final DateTime? date;
  final bool readOnly;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final text = date == null
        ? 'اختياري'
        : '${date!.year}-${date!.month.toString().padLeft(2, '0')}-${date!.day.toString().padLeft(2, '0')}';

    return WatadLabeledField(
      label: label,
      child: InkWell(
        onTap: readOnly
            ? null
            : () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (picked != null) onPicked(picked);
              },
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: readOnly ? colors.panel : colors.canvas,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.borderStrong),
          ),
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: date == null ? colors.textMuted : colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _GridHeaderCell extends StatelessWidget {
  const _GridHeaderCell(this.text, {this.width, this.flex});

  final String text;
  final double? width;
  final int? flex;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final child = Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
    );
    if (flex != null) return Expanded(flex: flex!, child: child);
    return SizedBox(width: width, child: child);
  }
}

class _FooterStatPill extends StatelessWidget {
  const _FooterStatPill({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 10, color: colors.textMuted),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: valueColor ?? colors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
