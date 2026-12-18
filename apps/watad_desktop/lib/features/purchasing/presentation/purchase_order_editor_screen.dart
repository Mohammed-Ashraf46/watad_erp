import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../models/purchase_order_models.dart';
import '../providers/purchase_orders_provider.dart';
import '../utils/purchase_order_line_factory.dart';
import '../utils/purchase_order_utils.dart';
import 'widgets/product_advanced_search_dialog.dart';
import 'widgets/purchase_order_editor_dialogs.dart';
import 'widgets/watad_floating_toast.dart';
import 'widgets/watad_supplier_picker_field.dart';
import 'widgets/watad_unified_discount_field.dart';

class _PoUndoSnapshot {
  const _PoUndoSnapshot({
    required this.lines,
    required this.discountType,
    required this.discountValue,
    required this.description,
  });

  final List<PurchaseOrderLine> lines;
  final HeaderDiscountType discountType;
  final String discountValue;
  final String description;
}

class _LineRowControllers {
  _LineRowControllers(PurchaseOrderLine line)
      : qty = TextEditingController(text: _fmtNum(line.orderedQty)),
        bonus = TextEditingController(text: _fmtNum(line.bonusQty)),
        cost = TextEditingController(text: line.unitCost.toStringAsFixed(2)),
        sellingPrice = TextEditingController(
          text: line.sellingPrice.toStringAsFixed(2),
        ),
        discount = TextEditingController(
          text: _fmtNum(line.lineDiscountPercent),
        ),
        tax = TextEditingController(text: _fmtNum(line.taxPercent)),
        focusNodes = List<FocusNode>.generate(7, (_) => FocusNode());

  final TextEditingController qty;
  final TextEditingController bonus;
  final TextEditingController cost;
  final TextEditingController sellingPrice;
  final TextEditingController discount;
  final TextEditingController tax;

  /// Columns: [0: uom, 1: qty, 2: bonus, 3: cost, 4: sellingPrice, 5: disc, 6: tax]
  final List<FocusNode> focusNodes;

  static String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  void syncFromLine(PurchaseOrderLine line) {
    final qText = _fmtNum(line.orderedQty);
    if (qty.text != qText) qty.text = qText;
    final bText = _fmtNum(line.bonusQty);
    if (bonus.text != bText) bonus.text = bText;
    final cText = line.unitCost.toStringAsFixed(2);
    if (cost.text != cText) cost.text = cText;
    final sText = line.sellingPrice.toStringAsFixed(2);
    if (sellingPrice.text != sText) sellingPrice.text = sText;
    final dText = _fmtNum(line.lineDiscountPercent);
    if (discount.text != dText) discount.text = dText;
    final tText = _fmtNum(line.taxPercent);
    if (tax.text != tText) tax.text = tText;
  }

  void dispose() {
    qty.dispose();
    bonus.dispose();
    cost.dispose();
    sellingPrice.dispose();
    discount.dispose();
    tax.dispose();
    for (final f in focusNodes) {
      f.dispose();
    }
  }
}

/// Full rapid-entry Purchase Order creation & editing screen (Phase 4A-3).
class PurchaseOrderEditorScreen extends ConsumerStatefulWidget {
  const PurchaseOrderEditorScreen({
    super.key,
    required this.tabId,
    this.orderId,
  });

  final String tabId;
  final String? orderId;

  @override
  ConsumerState<PurchaseOrderEditorScreen> createState() =>
      _PurchaseOrderEditorScreenState();
}

class _PurchaseOrderEditorScreenState
    extends ConsumerState<PurchaseOrderEditorScreen> {
  static const int _maxUndoHistory = 30;

  // Persisted/active PO identity (null = Create Mode)
  String? _activeOrderId;
  int? _sequenceNumber;
  PurchaseOrderStatus _status = PurchaseOrderStatus.draft;
  PurchaseOrderPriority _priority = PurchaseOrderPriority.normal;
  PurchaseOrderSource _source = PurchaseOrderSource.manual;

  String? _supplierId;
  String? _warehouseId;
  late DateTime _orderDate;
  DateTime? _expectedDeliveryDate;

  final TextEditingController _notesCtrl = TextEditingController();
  HeaderDiscountType _headerDiscountType = HeaderDiscountType.percent;
  final TextEditingController _headerDiscountCtrl =
      TextEditingController(text: '0');

  // Supplier searchable picker (F1 — name & numeric code only)
  final TextEditingController _supplierSearchCtrl = TextEditingController();
  final FocusNode _supplierFocus = FocusNode();
  final LayerLink _supplierLayerLink = LayerLink();
  OverlayEntry? _supplierOverlayEntry;
  int _supplierHighlightIdx = 0;

  // Direct Code/Barcode Item Entry (F2)
  final TextEditingController _omniboxCtrl = TextEditingController();
  final FocusNode _omniboxFocus = FocusNode();
  final LayerLink _omniboxLayerLink = LayerLink();
  OverlayEntry? _omniboxOverlayEntry;
  int _omniboxHighlightIdx = 0;
  Timer? _nameSearchDebounce;
  List<WatadProduct> _debouncedNameMatches = const [];

  WatadProduct? _pendingProduct;
  ProductUnitConfig? _pendingUnit;
  String? _pendingFlavorNote;
  final TextEditingController _quickQtyCtrl = TextEditingController(text: '1');
  final FocusNode _quickQtyFocus = FocusNode();

  // Lines & controllers
  final List<PurchaseOrderLine> _lines = [];
  final Map<String, _LineRowControllers> _rowCtrls = {};
  final ScrollController _gridHScroll = ScrollController();
  final ScrollController _gridVScroll = ScrollController();

  // Undo / Redo stacks
  final List<_PoUndoSnapshot> _undoStack = [];
  final List<_PoUndoSnapshot> _redoStack = [];

  // O(1) Product Index cache
  List<WatadProduct>? _indexedSource;
  ProductFastIndex? _fastIndex;

  // Top floating toast controller
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  bool _isHeaderCollapsed = false;
  bool _isDirty = false;
  String? _lastHighlightedLineId;
  Timer? _highlightTimer;
  Timer? _supplierHideTimer;
  Timer? _omniboxHideTimer;
  String? _validationError;

  bool get _isReadOnly =>
      _status == PurchaseOrderStatus.received ||
      _status == PurchaseOrderStatus.closedShort ||
      _status == PurchaseOrderStatus.cancelled;

  ProductFastIndex _getFastIndex(List<WatadProduct> products) {
    if (!identical(_indexedSource, products) || _fastIndex == null) {
      _indexedSource = products;
      _fastIndex = ProductFastIndex.fromProducts(products);
    }
    return _fastIndex!;
  }

  @override
  void initState() {
    super.initState();
    _initEditorState(widget.orderId);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);

    _supplierFocus.addListener(() {
      if (_supplierFocus.hasFocus && !_isReadOnly) {
        _supplierHideTimer?.cancel();
        _showSupplierOverlay();
      } else {
        _supplierHideTimer?.cancel();
        _supplierHideTimer = Timer(const Duration(milliseconds: 150), () {
          if (mounted && !_supplierFocus.hasFocus) {
            _hideSupplierOverlay();
          }
        });
      }
    });

    _omniboxFocus.addListener(() {
      if (_omniboxFocus.hasFocus) {
        _omniboxHideTimer?.cancel();
      } else {
        _omniboxHideTimer?.cancel();
        _omniboxHideTimer = Timer(const Duration(milliseconds: 150), () {
          if (mounted && !_omniboxFocus.hasFocus) {
            _hideOmniboxOverlay();
          }
        });
      }
    });

    // Auto-focus Supplier field on new PO mount
    if (widget.orderId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isReadOnly) {
          _focusSupplierSelectAll();
        }
      });
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!mounted) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;

    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;

    if (key == LogicalKeyboardKey.f1) {
      _focusSupplierSelectAll();
      return true;
    }
    if (key == LogicalKeyboardKey.f2) {
      _focusOmniboxSelectAll();
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      if (!_isReadOnly) {
        _openAdvancedSearchDialog();
      }
      return true;
    }
    if (ctrl && key == LogicalKeyboardKey.keyS) {
      _saveOrder(approveAndSend: false);
      return true;
    }
    if (ctrl && key == LogicalKeyboardKey.enter) {
      _saveOrder(approveAndSend: true);
      return true;
    }
    if (ctrl && shift && key == LogicalKeyboardKey.keyZ) {
      _redo();
      return true;
    }
    if (ctrl && key == LogicalKeyboardKey.keyY) {
      _redo();
      return true;
    }
    if (ctrl && key == LogicalKeyboardKey.keyZ) {
      _undo();
      return true;
    }
    if (key == LogicalKeyboardKey.escape) {
      _hideOmniboxOverlay();
      _hideSupplierOverlay();
      return false;
    }
    return false;
  }

  void _initEditorState(String? orderId) {
    final ordersState = ref.read(purchaseOrdersProvider);
    final warehouses = ref.read(warehousesProvider);
    final partners = ref.read(partnersProvider);

    _undoStack.clear();
    _redoStack.clear();

    final existing = ordersState.byId(orderId);
    if (existing != null) {
      _activeOrderId = existing.id;
      _sequenceNumber = existing.sequenceNumber;
      _status = existing.status;
      _priority = existing.priority;
      _source = existing.source;
      _supplierId = existing.supplierId;
      _warehouseId = existing.warehouseId;
      _orderDate = existing.orderDate;
      _expectedDeliveryDate = existing.expectedDeliveryDate;
      _notesCtrl.text = existing.notes;
      _headerDiscountType = existing.headerDiscountType;
      final discVal = existing.headerDiscountValue > 0
          ? existing.headerDiscountValue
          : (existing.headerDiscountFixed > 0
              ? existing.headerDiscountFixed
              : existing.headerDiscountPercent);
      _headerDiscountCtrl.text = discVal % 1 == 0
          ? discVal.toStringAsFixed(0)
          : discVal.toStringAsFixed(2);

      for (final p in partners) {
        if (p.id == existing.supplierId) {
          _supplierSearchCtrl.text = p.nameAr;
          break;
        }
      }
      if (_supplierSearchCtrl.text.isEmpty) {
        _supplierSearchCtrl.text = existing.supplierNameSnapshot;
      }

      _clearLines();
      for (final l in existing.lines) {
        _lines.add(l);
        _rowCtrls[l.lineId] = _LineRowControllers(l);
      }
      _isDirty = false;
    } else {
      _activeOrderId = null;
      _sequenceNumber = null;
      _status = PurchaseOrderStatus.draft;
      _priority = PurchaseOrderPriority.normal;
      _source = PurchaseOrderSource.manual;
      _supplierId = null;
      _supplierSearchCtrl.clear();

      final defaultWh = warehouses.cast<WatadWarehouse?>().firstWhere(
            (w) => w != null && w.isActive && w.isDefaultPurchase,
            orElse: () => warehouses.cast<WatadWarehouse?>().firstWhere(
                  (w) => w != null && w.isActive,
                  orElse: () =>
                      warehouses.isNotEmpty ? warehouses.first : null,
                ),
          );
      _warehouseId = defaultWh?.id;

      final now = DateTime.now();
      _orderDate = DateTime(now.year, now.month, now.day, 10, 0);
      _expectedDeliveryDate = null; // Optional by default
      _notesCtrl.clear();
      _headerDiscountType = HeaderDiscountType.percent;
      _headerDiscountCtrl.text = '0';
      _clearLines();
      _isDirty = false;
    }
  }

  void _clearLines() {
    for (final c in _rowCtrls.values) {
      c.dispose();
    }
    _rowCtrls.clear();
    _lines.clear();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _highlightTimer?.cancel();
    _supplierHideTimer?.cancel();
    _omniboxHideTimer?.cancel();
    _nameSearchDebounce?.cancel();
    _toast.dismiss();
    _hideSupplierOverlay();
    _hideOmniboxOverlay();
    _notesCtrl.dispose();
    _headerDiscountCtrl.dispose();
    _supplierSearchCtrl.dispose();
    _supplierFocus.dispose();
    _omniboxCtrl.dispose();
    _omniboxFocus.dispose();
    _quickQtyCtrl.dispose();
    _quickQtyFocus.dispose();
    _gridHScroll.dispose();
    _gridVScroll.dispose();
    _clearLines();
    super.dispose();
  }

  // ── Undo / Redo Engine ───────────────────────────────────────────────────

  void _recordUndoSnapshot(String description) {
    _undoStack.add(
      _PoUndoSnapshot(
        lines: List<PurchaseOrderLine>.from(_lines),
        discountType: _headerDiscountType,
        discountValue: _headerDiscountCtrl.text,
        description: description,
      ),
    );
    if (_undoStack.length > _maxUndoHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _restoreSnapshot(_PoUndoSnapshot snap) {
    setState(() {
      _clearLines();
      for (final l in snap.lines) {
        _lines.add(l);
        _rowCtrls[l.lineId] = _LineRowControllers(l);
      }
      _headerDiscountType = snap.discountType;
      _headerDiscountCtrl.text = snap.discountValue;
      _isDirty = true;
    });
  }

  void _undo() {
    if (_isReadOnly || _undoStack.isEmpty) return;
    final snap = _undoStack.removeLast();
    _redoStack.add(
      _PoUndoSnapshot(
        lines: List<PurchaseOrderLine>.from(_lines),
        discountType: _headerDiscountType,
        discountValue: _headerDiscountCtrl.text,
        description: snap.description,
      ),
    );
    _restoreSnapshot(snap);
    _showToast('تم التراجع: ${snap.description}', tone: WatadToastTone.info);
  }

  void _redo() {
    if (_isReadOnly || _redoStack.isEmpty) return;
    final snap = _redoStack.removeLast();
    _undoStack.add(
      _PoUndoSnapshot(
        lines: List<PurchaseOrderLine>.from(_lines),
        discountType: _headerDiscountType,
        discountValue: _headerDiscountCtrl.text,
        description: snap.description,
      ),
    );
    _restoreSnapshot(snap);
    _showToast('تمت الإعادة: ${snap.description}', tone: WatadToastTone.info);
  }

  // ── Computed Totals ──────────────────────────────────────────────────────

  String _displayCode(PurchaseOrdersNotifier notifier) =>
      _sequenceNumber != null
          ? PurchaseOrder.formatCode(_sequenceNumber!)
          : notifier.peekNextCode();

  double get _headerDiscountVal =>
      (double.tryParse(_headerDiscountCtrl.text) ?? 0).clamp(0.0, 9999999.0);

  double get _linesGrossSubtotal =>
      _lines.fold(0.0, (s, l) => s + l.grossAmount);

  double get _linesNetSubtotal => _lines.fold(0.0, (s, l) => s + l.netTotal);

  double get _headerDiscountAmount {
    final sub = _linesNetSubtotal;
    if (_headerDiscountType == HeaderDiscountType.percent) {
      final pct = _headerDiscountVal.clamp(0.0, 100.0);
      return (sub * (pct / 100)).clamp(0.0, sub);
    }
    return _headerDiscountVal.clamp(0.0, sub);
  }

  double get _totalDiscounts {
    var lineDiscounts = 0.0;
    for (final l in _lines) {
      lineDiscounts += l.discountAmount;
    }
    return lineDiscounts + _headerDiscountAmount;
  }

  double get _totalTax => _lines.fold(0.0, (s, l) => s + l.taxAmount);

  double get _draftNetTotal =>
      (_linesNetSubtotal - _headerDiscountAmount).clamp(0.0, double.infinity);

  double get _totalOrderedQty => _lines.fold(0.0, (s, l) => s + l.orderedQty);

  double get _totalBonusQty => _lines.fold(0.0, (s, l) => s + l.bonusQty);

  int get _priceAlertsCount => _lines.where((l) => l.hasPriceIncrease).length;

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

  PurchaseOrder _buildDraftModel({
    required PurchaseOrderStatus targetStatus,
  }) {
    final allPartners = ref.read(partnersProvider);
    final allWarehouses = ref.read(warehousesProvider);
    final sup = _selectedSupplier(allPartners);
    final wh = _selectedWarehouse(allWarehouses);
    final existing = _activeOrderId != null
        ? ref.read(purchaseOrdersProvider).byId(_activeOrderId)
        : null;

    final seq =
        _sequenceNumber ?? ref.read(purchaseOrdersProvider).nextSequenceNumber;

    return PurchaseOrder(
      id: _activeOrderId ?? '',
      sequenceNumber: seq,
      supplierId: sup?.id ?? _supplierId ?? '',
      supplierCodeSnapshot: sup?.code ?? existing?.supplierCodeSnapshot ?? '',
      supplierNameSnapshot: sup?.nameAr ??
          (_supplierSearchCtrl.text.isNotEmpty
              ? _supplierSearchCtrl.text
              : existing?.supplierNameSnapshot ?? 'مورد غير محدد'),
      repNameSnapshot: sup?.primaryContact?.name ?? '',
      repPhoneSnapshot: sup?.primaryContact?.phone ?? sup?.phone ?? '',
      warehouseId: wh?.id ?? _warehouseId ?? '',
      warehouseNameSnapshot: wh?.name ?? existing?.warehouseNameSnapshot ?? '',
      orderDate: _orderDate,
      expectedDeliveryDate: _expectedDeliveryDate,
      status: targetStatus,
      priority: _priority,
      source: _source,
      headerDiscountType: _headerDiscountType,
      headerDiscountValue: _headerDiscountVal,
      headerDiscountPercent: _headerDiscountType == HeaderDiscountType.percent
          ? _headerDiscountVal.clamp(0.0, 100.0)
          : 0,
      headerDiscountFixed: _headerDiscountType == HeaderDiscountType.fixed
          ? _headerDiscountVal
          : 0,
      notes: _notesCtrl.text.trim(),
      paymentTermsLabel: sup == null
          ? 'آجل 15 يوم'
          : (sup.paymentPolicy == PaymentPolicy.cash
              ? 'نقدي عند الاستلام'
              : 'آجل ${sup.paymentDays} يوم'),
      lines: List<PurchaseOrderLine>.unmodifiable(_lines),
      auditLog: existing?.auditLog ?? const [],
      createdBy: existing?.createdBy ?? 'طارق إبراهيم',
    );
  }

  // ── Line Mutations ───────────────────────────────────────────────────────

  void _triggerLineHighlight(String lineId) {
    _highlightTimer?.cancel();
    setState(() => _lastHighlightedLineId = lineId);
    _highlightTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _lastHighlightedLineId = null);
      }
    });
  }

  void _addOrMergeProduct(
    WatadProduct product, {
    ProductUnitConfig? unit,
    double qty = 1,
    String? flavorNote,
    bool fromShortageDialog = false,
    bool recordUndo = true,
  }) {
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final targetUnit =
        unit ?? PurchaseOrderLineFactory.selectDefaultPurchaseUnit(product);

    final existingIdx = _lines.indexWhere(
      (l) => l.productId == product.id && l.unitId == targetUnit.unitId,
    );

    if (recordUndo) {
      _recordUndoSnapshot('إضافة ${product.nameAr}');
    }

    if (existingIdx != -1) {
      final existing = _lines[existingIdx];
      final updated = existing.copyWith(
        orderedQty: existing.orderedQty + qty,
        lineNote: (flavorNote != null &&
                flavorNote.trim().isNotEmpty &&
                (existing.lineNote == null || existing.lineNote!.isEmpty))
            ? 'نكهة/متغير: ${flavorNote.trim()}'
            : existing.lineNote,
      );
      setState(() {
        _lines[existingIdx] = updated;
        _rowCtrls[updated.lineId]?.syncFromLine(updated);
        _isDirty = true;
        _validationError = null;
      });
      _triggerLineHighlight(updated.lineId);
      _showToast(
        'تم دمج الكمية على ${product.nameAr} (+${_fmtQty(qty)})',
        tone: WatadToastTone.info,
      );
    } else {
      final newLine = PurchaseOrderLineFactory.createLineFromProduct(
        product,
        preferredUom: targetUnit,
        orderedQty: qty,
        matchedFlavorNote: flavorNote,
        unitNamesById: unitNames,
      );
      setState(() {
        if (fromShortageDialog && _lines.isEmpty) {
          _source = PurchaseOrderSource.autoShortages;
        }
        _lines.add(newLine);
        _rowCtrls[newLine.lineId] = _LineRowControllers(newLine);
        _isDirty = true;
        _validationError = null;
      });
      _triggerLineHighlight(newLine.lineId);
      if (flavorNote != null && flavorNote.trim().isNotEmpty) {
        _showToast(
          'تمت إضافة ${product.nameAr} ($flavorNote)',
          tone: WatadToastTone.success,
        );
      }
    }
  }

  void _deleteLineAt(int index) {
    if (_isReadOnly || index < 0 || index >= _lines.length) return;
    final removed = _lines[index];
    _recordUndoSnapshot('حذف ${removed.productName}');
    setState(() {
      _lines.removeAt(index);
      _rowCtrls.remove(removed.lineId)?.dispose();
      _isDirty = true;
    });
    _showToast(
      'تم حذف ${removed.productName}',
      tone: WatadToastTone.warning,
      actionLabel: 'تراجع',
      onAction: _undo,
    );
  }

  // ── Quick Entry & Focus Flow ─────────────────────────────────────────────

  void _commitPendingQuickEntry() {
    final prod = _pendingProduct;
    if (prod == null) return;
    final qty = double.tryParse(_quickQtyCtrl.text.trim()) ?? 1;
    if (qty <= 0) {
      _showToast('يرجى إدخال كمية أكبر من صفر', tone: WatadToastTone.error);
      return;
    }
    _addOrMergeProduct(
      prod,
      unit: _pendingUnit,
      qty: qty,
      flavorNote: _pendingFlavorNote,
    );
    setState(() {
      _pendingProduct = null;
      _pendingUnit = null;
      _pendingFlavorNote = null;
      _omniboxCtrl.clear();
      _quickQtyCtrl.text = '1';
      _omniboxHighlightIdx = 0;
      _debouncedNameMatches = const [];
    });
    _hideOmniboxOverlay();
    _focusOmniboxSelectAll();
  }

  void _handleOmniboxSubmitted(
    String value,
    List<WatadProduct> allProducts,
  ) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;

    final index = _getFastIndex(allProducts);
    final exact = index.lookupExact(trimmed);
    if (exact != null) {
      final unit = exact.matchedUnit ??
          PurchaseOrderLineFactory.selectDefaultPurchaseUnit(exact.product);
      setState(() {
        _pendingProduct = exact.product;
        _pendingUnit = unit;
        _pendingFlavorNote = exact.matchedFlavorLabel;
        _omniboxCtrl.text = exact.product.nameAr;
        _quickQtyCtrl.text = '1';
      });
      _hideOmniboxOverlay();
      _focusAndSelectQuickQty();
      return;
    }

    if (_debouncedNameMatches.isNotEmpty) {
      final idx =
          _omniboxHighlightIdx.clamp(0, _debouncedNameMatches.length - 1);
      final picked = _debouncedNameMatches[idx];
      final unit = PurchaseOrderLineFactory.selectDefaultPurchaseUnit(picked);
      setState(() {
        _pendingProduct = picked;
        _pendingUnit = unit;
        _pendingFlavorNote = null;
        _omniboxCtrl.text = picked.nameAr;
        _quickQtyCtrl.text = '1';
      });
      _hideOmniboxOverlay();
      _focusAndSelectQuickQty();
      return;
    }

    _showToast(
      'الكود أو الباركود غير موجود — اضغط F3 للبحث بالاسم',
      tone: WatadToastTone.warning,
    );
    _focusOmniboxSelectAll();
  }

  void _focusAndSelectQuickQty() {
    _quickQtyFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _quickQtyCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _quickQtyCtrl.text.length,
        );
      }
    });
  }

  void _focusSupplierSelectAll() {
    if (_isReadOnly) return;
    _supplierFocus.requestFocus();
    _showSupplierOverlay();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _supplierSearchCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _supplierSearchCtrl.text.length,
        );
      }
    });
  }

  void _focusOmniboxSelectAll() {
    if (_isReadOnly) return;
    _omniboxFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _omniboxCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _omniboxCtrl.text.length,
        );
      }
    });
  }

  Future<void> _openAdvancedSearchDialog() async {
    final sup = _selectedSupplier(ref.read(partnersProvider));
    final picked = await showDialog<WatadProduct>(
      context: context,
      builder: (_) => ProductAdvancedSearchDialog(
        supplierName: sup?.nameAr,
        warehouseId: _warehouseId ?? 'wh_2',
      ),
    );
    if (picked != null && mounted) {
      final unit = PurchaseOrderLineFactory.selectDefaultPurchaseUnit(picked);
      setState(() {
        _pendingProduct = picked;
        _pendingUnit = unit;
        _pendingFlavorNote = null;
        _omniboxCtrl.text = picked.nameAr;
        _quickQtyCtrl.text = '1';
      });
      _focusAndSelectQuickQty();
    } else if (mounted) {
      _focusOmniboxSelectAll();
    }
  }

  // ── Grid Cell-to-Cell Navigation Matrix ──────────────────────────────────

  void _focusGridCell(int rowIndex, int colIndex) {
    if (rowIndex < 0 || rowIndex >= _lines.length) return;
    final line = _lines[rowIndex];
    final ctrls = _rowCtrls[line.lineId];
    if (ctrls == null) return;
    final c = colIndex.clamp(0, ctrls.focusNodes.length - 1);
    ctrls.focusNodes[c].requestFocus();
  }

  void _moveCellForward(int rowIndex, int colIndex) {
    if (colIndex < 6) {
      _focusGridCell(rowIndex, colIndex + 1);
    } else if (rowIndex + 1 < _lines.length) {
      _focusGridCell(rowIndex + 1, 1); // Next row orderedQty
    } else {
      _focusOmniboxSelectAll();
    }
  }

  void _moveCellBackward(int rowIndex, int colIndex) {
    if (colIndex > 0) {
      _focusGridCell(rowIndex, colIndex - 1);
    } else if (rowIndex > 0) {
      _focusGridCell(rowIndex - 1, 6);
    }
  }

  // ── Save / Duplicate / Close ─────────────────────────────────────────────

  void _saveOrder({required bool approveAndSend}) {
    if (_isReadOnly) return;

    if (_supplierId == null || _supplierId!.isEmpty) {
      setState(() => _validationError = 'يرجى اختيار المورد أولاً.');
      return;
    }
    if (_warehouseId == null || _warehouseId!.isEmpty) {
      setState(() => _validationError = 'يرجى اختيار المخزن المستلم.');
      return;
    }

    if (approveAndSend) {
      if (_lines.isEmpty) {
        setState(
          () => _validationError = 'لا يمكن اعتماد أمر شراء بدون أصناف.',
        );
        return;
      }
      final invalidLine = _lines.any(
        (l) => l.orderedQty <= 0 || l.unitCost < 0,
      );
      if (invalidLine) {
        setState(
          () => _validationError =
              'تأكد أن جميع البنود بكمية أكبر من صفر وتكلفة صالحة.',
        );
        return;
      }
    } else if (_lines.any((l) => l.orderedQty <= 0)) {
      _showToast(
        'تنبيه: يوجد بند بكمية صفرية في المسودة',
        tone: WatadToastTone.warning,
      );
    }

    final targetStatus = approveAndSend
        ? PurchaseOrderStatus.sent
        : (_activeOrderId != null && _status != PurchaseOrderStatus.draft
            ? _status
            : PurchaseOrderStatus.draft);

    final po = _buildDraftModel(targetStatus: targetStatus);
    final notifier = ref.read(purchaseOrdersProvider.notifier);

    late final PurchaseOrder saved;
    if (_activeOrderId == null) {
      saved = notifier.createOrder(po);
    } else {
      notifier.updateOrder(po);
      saved = po;
    }

    setState(() {
      _activeOrderId = saved.id;
      _sequenceNumber = saved.sequenceNumber;
      _status = saved.status;
      _isDirty = false;
      _validationError = null;
    });

    _showToast(
      approveAndSend
          ? 'تم اعتماد وإرسال الأمر ${saved.code} بنجاح'
          : 'تم حفظ الأمر ${saved.code} بنجاح',
      tone: WatadToastTone.success,
    );
  }

  void _duplicateReadOnlyIntoDraft() {
    if (_activeOrderId == null) return;
    final duplicated = ref
        .read(purchaseOrdersProvider.notifier)
        .duplicateOrder(_activeOrderId!);
    if (duplicated == null) return;
    _initEditorState(duplicated.id);
    setState(() {});
    _showToast(
      'تم إنشاء نسخة مسودة جديدة ${duplicated.code}',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _handleClose() async {
    if (!_isDirty) {
      ref.read(workspaceProvider.notifier).closeTab(widget.tabId);
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = ctx.watadColors;
        final spacing = ctx.watadSpacing;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: colors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(spacing.borderRadius),
              side: BorderSide(color: colors.borderStrong, width: 1),
            ),
            title: const Text('تجاهل التعديلات؟'),
            content: const Text(
              'يوجد تعديلات غير محفوظة على أمر الشراء. هل تريد إغلاق التبويب وتجاهل التعديلات؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('متابعة التعديل'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.rose.primary,
                ),
                child: const Text('تجاهل وإغلاق'),
              ),
            ],
          ),
        );
      },
    );
    if (confirm == true && mounted) {
      ref.read(workspaceProvider.notifier).closeTab(widget.tabId);
    }
  }

  void _showToast(
    String message, {
    WatadToastTone tone = WatadToastTone.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    _toast.show(
      context,
      message: message,
      tone: tone,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _fmtQty(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final partners = ref.watch(partnersProvider);
    final suppliers =
        partners.where((p) => p.isSupplier && p.isActive).toList();
    final warehouses = ref.watch(warehousesProvider);
    final activeWarehouses = warehouses.where((w) => w.isActive).toList();
    final allProducts = ref.watch(productsProvider).products;
    final units = ref.watch(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final notifier = ref.read(purchaseOrdersProvider.notifier);

    final selectedSup = _selectedSupplier(partners);
    final selectedWh = _selectedWarehouse(warehouses);
    final displayCode = _displayCode(notifier);

    final shortageSuggestions = (_supplierId != null && _warehouseId != null)
        ? PurchaseOrderShortageCalculator.calculateSupplierShortages(
            supplierId: _supplierId!,
            supplierName: selectedSup?.nameAr,
            warehouseId: _warehouseId!,
            allProducts: allProducts,
            existingProductIdsInOrder: {for (final l in _lines) l.productId},
          )
        : const <SupplierShortageSuggestion>[];

    return FocusTraversalGroup(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox.expand(
          child: Container(
            color: colors.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Top Sticky Action Header
                _buildTopActionHeader(
                  context,
                  colors: colors,
                  spacing: spacing,
                  textTheme: textTheme,
                  displayCode: displayCode,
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

              // 2. Collapsible Header Metadata Card (full width)
              _buildMetadataCard(
                context,
                colors: colors,
                spacing: spacing,
                textTheme: textTheme,
                suppliers: suppliers,
                selectedSup: selectedSup,
                warehouses: activeWarehouses,
                selectedWh: selectedWh,
              ),

              // 3. Quick Entry Omnibox & Power Actions Toolbar (full width)
              if (!_isReadOnly)
                _buildQuickEntryToolbar(
                  context,
                  colors: colors,
                  spacing: spacing,
                  textTheme: textTheme,
                  allProducts: allProducts,
                  unitNames: unitNames,
                  selectedSup: selectedSup,
                  selectedWh: selectedWh,
                  shortageSuggestions: shortageSuggestions,
                ),

              // 4. Middle Lines Area (Expanded — fills all remaining vertical space)
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: RepaintBoundary(
                    child: _buildLinesGrid(
                      context,
                      colors: colors,
                      spacing: spacing,
                      textTheme: textTheme,
                      allProducts: allProducts,
                      unitNames: unitNames,
                      selectedSup: selectedSup,
                      selectedWh: selectedWh,
                      shortageSuggestions: shortageSuggestions,
                    ),
                  ),
                ),
              ),

              // 5. Bottom Financial Summary Footer Bar (permanently pinned flush)
              _buildBottomSummaryBar(
                context,
                colors: colors,
                spacing: spacing,
                textTheme: textTheme,
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildTopActionHeader(
    BuildContext context, {
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
    required String displayCode,
  }) {
    final statusPal = _statusColor(colors, _status);
    final isUrgent = _priority == PurchaseOrderPriority.urgent;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.border, width: 1),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Code pill
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colors.indigo.tintBg,
                  border: Border.all(color: colors.indigo.tintBorder, width: 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  displayCode,
                  style: context.tabularStyle(
                    textTheme.labelMedium?.copyWith(
                      color: colors.indigo.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              // Status badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusPal.tintBg,
                  border: Border.all(color: statusPal.tintBorder, width: 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  _status.labelAr,
                  style: textTheme.labelSmall?.copyWith(
                    color: statusPal.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              // Priority pill toggle
              InkWell(
                onTap: _isReadOnly
                    ? null
                    : () {
                        setState(() {
                          _priority = isUrgent
                              ? PurchaseOrderPriority.normal
                              : PurchaseOrderPriority.urgent;
                          _isDirty = true;
                        });
                      },
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isUrgent ? colors.rose.tintBg : colors.panel,
                    border: Border.all(
                      color: isUrgent ? colors.rose.tintBorder : colors.border,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isUrgent ? Icons.bolt : Icons.schedule,
                        size: 13,
                        color: isUrgent
                            ? colors.rose.primary
                            : colors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _priority.labelAr,
                        style: textTheme.labelSmall?.copyWith(
                          color: isUrgent
                              ? colors.rose.primary
                              : colors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Undo / Redo buttons
              if (!_isReadOnly) ...[
                IconButton(
                  tooltip: _undoStack.isEmpty
                      ? 'تراجع (Ctrl+Z)'
                      : 'تراجع: ${_undoStack.last.description} (Ctrl+Z)',
                  onPressed: _undoStack.isEmpty ? null : _undo,
                  icon: const Icon(Icons.undo, size: 17),
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  tooltip: _redoStack.isEmpty
                      ? 'إعادة (Ctrl+Y)'
                      : 'إعادة: ${_redoStack.last.description} (Ctrl+Y)',
                  onPressed: _redoStack.isEmpty ? null : _redo,
                  icon: const Icon(Icons.redo, size: 17),
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],

              if (_isDirty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: colors.amber.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'تعديلات غير محفوظة',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.amber.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.orderId != null && widget.orderId!.isNotEmpty)
                WatadAuditHistoryButton(
                  module: AuditModule.purchasing,
                  entityType: 'purchase_order',
                  entityId: widget.orderId!,
                  entityCode: displayCode,
                  entityTitle: 'أمر شراء $displayCode',
                ),
              // WhatsApp Copy Split Menu
              PopupMenuButton<bool>(
                tooltip: 'نسخ ملخص للواتساب',
                onSelected: (includePrices) {
                  final draft = _buildDraftModel(targetStatus: _status);
                  final text = PurchaseOrderShareFormatter.formatForWhatsApp(
                    draft,
                    includePrices: includePrices,
                  );
                  Clipboard.setData(ClipboardData(text: text));
                  if (widget.orderId != null && widget.orderId!.isNotEmpty) {
                    ref.read(auditLogProvider.notifier).record(
                          module: AuditModule.purchasing,
                          action: AuditAction.exported,
                          severity: AuditSeverity.info,
                          entityType: 'purchase_order',
                          entityId: widget.orderId!,
                          entityCode: displayCode,
                          entityTitle:
                              'أمر شراء $displayCode - ${draft.supplierNameSnapshot}',
                          summaryAr: includePrices
                              ? 'نسخ ملخص أمر الشراء بالأسعار للواتساب'
                              : 'نسخ ملخص أمر الشراء (كميات فقط) للواتساب',
                        );
                  }
                  _showToast(
                    includePrices
                        ? 'تم نسخ أمر الشراء بالأسعار للواتساب'
                        : 'تم نسخ الكميات فقط للواتساب',
                    tone: WatadToastTone.success,
                  );
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: true,
                    child: Text('نسخ بالأسعار'),
                  ),
                  PopupMenuItem(
                    value: false,
                    child: Text('نسخ كميات فقط'),
                  ),
                ],
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: colors.teal.tintBg,
                    border: Border.all(color: colors.teal.tintBorder, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.share_outlined,
                        size: 15,
                        color: colors.teal.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'نسخ للواتساب',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.teal.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_drop_down,
                        size: 16,
                        color: colors.teal.primary,
                      ),
                    ],
                  ),
                ),
              ),

              if (!_isReadOnly) ...[
                OutlinedButton.icon(
                  onPressed: () => _saveOrder(approveAndSend: false),
                  icon: const Icon(Icons.save_outlined, size: 15),
                  label: const Text('حفظ كمسودة'),
                ),
                FilledButton.icon(
                  onPressed: () => _saveOrder(approveAndSend: true),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.emerald.primary,
                  ),
                  icon: const Icon(Icons.send_outlined, size: 15),
                  label: const Text('اعتماد وإرسال للمورد'),
                ),
              ],

              OutlinedButton(
                onPressed: _handleClose,
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyBanner(WatadColors colors, TextTheme textTheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: colors.amber.tintBg,
        border: Border(
          bottom: BorderSide(color: colors.amber.tintBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: colors.amber.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'هذا الأمر في حالة "${_status.labelAr}" ولا يمكن تعديله.',
              style: textTheme.labelMedium?.copyWith(
                color: colors.amber.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _duplicateReadOnlyIntoDraft,
            icon: const Icon(Icons.copy_all_outlined, size: 15),
            label: const Text('تكرار كأمر شراء جديد'),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataCard(
    BuildContext context, {
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
    required List<WatadPartner> suppliers,
    required WatadPartner? selectedSup,
    required List<WatadWarehouse> warehouses,
    required WatadWarehouse? selectedWh,
  }) {
    final dueSummary = _expectedDeliveryDate != null
        ? 'التسليم ${_fmtDate(_expectedDeliveryDate!)}'
        : 'التسليم غير محدد';

    if (_isHeaderCollapsed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(bottom: BorderSide(color: colors.border, width: 1)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.business_outlined,
              size: 15,
              color: colors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${selectedSup?.nameAr ?? "لم يتم اختيار مورد"} • ${selectedWh?.name ?? "بدون مخزن"} • ${_fmtDate(_orderDate)} ← $dueSummary',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _isHeaderCollapsed = false),
              icon: const Icon(Icons.keyboard_arrow_down, size: 16),
              label: const Text('إظهار بيانات الأمر'),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 900;
              return Wrap(
                spacing: 14,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  // Supplier Picker (F1)
                  SizedBox(
                    width: isNarrow ? constraints.maxWidth : 280,
                    child: _buildSupplierPickerField(
                      context,
                      colors: colors,
                      spacing: spacing,
                      textTheme: textTheme,
                      suppliers: suppliers,
                    ),
                  ),

                  // Order Date
                  SizedBox(
                    width: 166,
                    child: WatadLabeledField(
                      label: 'تاريخ الأمر',
                      isRequired: true,
                      child: InkWell(
                        onTap: _isReadOnly
                            ? null
                            : () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _orderDate,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null && mounted) {
                                  setState(() {
                                    _orderDate = picked;
                                    _isDirty = true;
                                  });
                                }
                              },
                        child: Container(
                          height: spacing.controlHeight + 4,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _isReadOnly ? colors.panel : colors.surface,
                            border: Border.all(color: colors.border, width: 1),
                            borderRadius:
                                BorderRadius.circular(spacing.borderRadius),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _fmtDate(_orderDate),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      context.tabularStyle(textTheme.bodySmall),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Optional Expected Delivery Date
                  SizedBox(
                    width: 185,
                    child: WatadLabeledField(
                      label: 'تاريخ التوريد المتوقع',
                      child: InkWell(
                        onTap: _isReadOnly
                            ? null
                            : () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _expectedDeliveryDate ??
                                      _orderDate.add(const Duration(days: 2)),
                                  firstDate: _orderDate,
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null && mounted) {
                                  setState(() {
                                    _expectedDeliveryDate = picked;
                                    _isDirty = true;
                                  });
                                }
                              },
                        child: Container(
                          height: spacing.controlHeight + 4,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _isReadOnly ? colors.panel : colors.surface,
                            border: Border.all(color: colors.border, width: 1),
                            borderRadius:
                                BorderRadius.circular(spacing.borderRadius),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.local_shipping_outlined,
                                size: 14,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _expectedDeliveryDate != null
                                      ? _fmtDate(_expectedDeliveryDate!)
                                      : 'غير محدد',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _expectedDeliveryDate != null
                                      ? context.tabularStyle(textTheme.bodySmall)
                                      : textTheme.bodySmall?.copyWith(
                                          color: colors.textMuted,
                                        ),
                                ),
                              ),
                              if (!_isReadOnly &&
                                  _expectedDeliveryDate != null)
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _expectedDeliveryDate = null;
                                      _isDirty = true;
                                    });
                                  },
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: colors.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Warehouse Dropdown
                  SizedBox(
                    width: 200,
                    child: WatadDropdownField<String?>(
                      label: 'المخزن المستلم',
                      isRequired: true,
                      value: warehouses.any((w) => w.id == _warehouseId)
                          ? _warehouseId
                          : null,
                      items: [
                        for (final w in warehouses)
                          DropdownMenuItem<String?>(
                            value: w.id,
                            child: Text(
                              w.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _isReadOnly
                          ? null
                          : (val) {
                              if (val == null) return;
                              setState(() {
                                _warehouseId = val;
                                _isDirty = true;
                              });
                            },
                    ),
                  ),

                  // Notes
                  SizedBox(
                    width: isNarrow ? constraints.maxWidth : 210,
                    child: WatadTextField(
                      controller: _notesCtrl,
                      label: 'ملحوظة',
                      hintText: 'تعليمات للمندوب...',
                      readOnly: _isReadOnly,
                      onChanged: (_) => setState(() => _isDirty = true),
                    ),
                  ),

                  // Collapse button
                  TextButton.icon(
                    onPressed: () => setState(() => _isHeaderCollapsed = true),
                    icon: const Icon(Icons.keyboard_arrow_up, size: 16),
                    label: const Text('إخفاء بيانات الأمر'),
                  ),
                ],
              );
            },
          ),

          if (selectedSup != null) ...[
            const SizedBox(height: 8),
            _buildSupplierContextStrip(colors, textTheme, selectedSup),
          ],
        ],
      ),
    );
  }

  List<WatadPartner> _filterSuppliers(List<WatadPartner> suppliers) {
    final q = _supplierSearchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return suppliers;
    final isNumeric = RegExp(r'^\d+$').hasMatch(q);
    return suppliers.where((s) {
      if (isNumeric) {
        return s.code.toLowerCase().contains(q);
      }
      return s.nameAr.toLowerCase().contains(q) ||
          s.code.toLowerCase().contains(q);
    }).toList();
  }

  void _selectSupplier(WatadPartner sup) {
    setState(() {
      _supplierId = sup.id;
      _supplierSearchCtrl.text = sup.nameAr;
      _supplierHighlightIdx = 0;
      _isDirty = true;
      _validationError = null;
    });
    _hideSupplierOverlay();
    _focusOmniboxSelectAll();
  }

  void _hideSupplierOverlay() {
    _supplierOverlayEntry?.remove();
    _supplierOverlayEntry = null;
  }

  void _showSupplierOverlay() {
    if (!mounted || _isReadOnly) return;
    if (_supplierOverlayEntry != null) {
      _supplierOverlayEntry!.markNeedsBuild();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _supplierOverlayEntry = OverlayEntry(
      builder: (_) {
        if (!mounted) return const SizedBox.shrink();
        final colors = context.watadColors;
        final spacing = context.watadSpacing;
        final textTheme = Theme.of(context).textTheme;
        final partners = ref.read(partnersProvider);
        final suppliers =
            partners.where((p) => p.isSupplier && p.isActive).toList();
        final matches = _filterSuppliers(suppliers);
        final safeIdx =
            matches.isEmpty ? 0 : _supplierHighlightIdx.clamp(0, matches.length - 1);

        return Positioned.fill(
          child: CompositedTransformFollower(
            link: _supplierLayerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 4),
            child: Align(
              alignment: Alignment.topRight,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Material(
                  elevation: 0,
                  color: colors.panel,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                    side: BorderSide(color: colors.borderStrong, width: 1),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 320,
                      maxHeight: 240,
                    ),
                    child: matches.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              'لا يوجد مورد مطابق',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: matches.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: colors.border),
                            itemBuilder: (_, idx) {
                              final s = matches[idx];
                              final highlighted = idx == safeIdx;
                              return InkWell(
                                onTap: () => _selectSupplier(s),
                                child: Container(
                                  color: highlighted
                                      ? colors.indigo.tintBg
                                      : null,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          s.nameAr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              textTheme.labelMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        s.code,
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.textMuted,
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
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_supplierOverlayEntry!);
  }

  Widget _buildSupplierPickerField(
    BuildContext context, {
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
    required List<WatadPartner> suppliers,
  }) {
    return WatadSupplierPickerField(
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
    );
  }

  Widget _buildSupplierContextStrip(
    WatadColors colors,
    TextTheme textTheme,
    WatadPartner sup,
  ) {
    final repName = sup.primaryContact?.name ?? 'المندوب المباشر';
    final repPhone = (sup.primaryContact?.phone.isNotEmpty ?? false)
        ? sup.primaryContact!.phone
        : sup.phone;
    final terms = sup.paymentPolicy == PaymentPolicy.cash
        ? 'نقدي عند الاستلام'
        : 'آجل ${sup.paymentDays} يوم';

    final target = sup.rebateAgreement.monthlyTarget;
    final currentPct = sup.monthlyPurchaseTargetPercent;
    final projectedPct = target <= 0
        ? 0.0
        : ((sup.performance.monthlyPurchases + _draftNetTotal) / target) * 100;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_outline, size: 14, color: colors.textSecondary),
              const SizedBox(width: 4),
              Text(
                repName,
                style: textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (repPhone.isNotEmpty) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: repPhone));
                    _showToast(
                      'تم نسخ رقم المندوب: $repPhone',
                      tone: WatadToastTone.info,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.blue.tintBg,
                      border: Border.all(color: colors.blue.tintBorder),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      repPhone,
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          color: colors.blue.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Text(
            'شروط الدفع: $terms',
            style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
          ),
          if (target > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: projectedPct >= 100
                    ? colors.emerald.tintBg
                    : colors.indigo.tintBg,
                border: Border.all(
                  color: projectedPct >= 100
                      ? colors.emerald.tintBorder
                      : colors.indigo.tintBorder,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'تارجت الشهر: ${currentPct.toStringAsFixed(0)}% ← ${projectedPct.toStringAsFixed(0)}%',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    color: projectedPct >= 100
                        ? colors.emerald.primary
                        : colors.indigo.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _hideOmniboxOverlay() {
    _omniboxOverlayEntry?.remove();
    _omniboxOverlayEntry = null;
  }

  void _onOmniboxChanged(String val, List<WatadProduct> allProducts) {
    _nameSearchDebounce?.cancel();
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _pendingProduct = null;
        _pendingUnit = null;
        _pendingFlavorNote = null;
        _omniboxHighlightIdx = 0;
        _debouncedNameMatches = const [];
      });
      _hideOmniboxOverlay();
      return;
    }

    // Never open a noisy name dropdown while scanning/typing numbers or barcodes
    if (RegExp(r'^\d+$').hasMatch(trimmed) || trimmed.length < 2) {
      setState(() {
        _omniboxHighlightIdx = 0;
        _debouncedNameMatches = const [];
      });
      _hideOmniboxOverlay();
      return;
    }

    // Controlled smart name suggestion: 200ms debounce, capped at 8 results
    _nameSearchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      final index = _getFastIndex(allProducts);
      final results = index.searchByName(trimmed, limit: 8);
      setState(() {
        _debouncedNameMatches = results;
        _omniboxHighlightIdx = 0;
      });
      _showOmniboxOverlay();
    });
  }

  void _showOmniboxOverlay() {
    if (!mounted || _isReadOnly) return;
    if (_omniboxOverlayEntry != null) {
      _omniboxOverlayEntry!.markNeedsBuild();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _omniboxOverlayEntry = OverlayEntry(
      builder: (_) {
        if (!mounted) return const SizedBox.shrink();
        final colors = context.watadColors;
        final spacing = context.watadSpacing;
        final textTheme = Theme.of(context).textTheme;
        final units = ref.read(unitsProvider);
        final unitNames = {for (final u in units) u.id: u.nameAr};
        final matches = _debouncedNameMatches;
        final safeIdx =
            matches.isEmpty ? 0 : _omniboxHighlightIdx.clamp(0, matches.length - 1);

        return Positioned.fill(
          child: CompositedTransformFollower(
            link: _omniboxLayerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 4),
            child: Align(
              alignment: Alignment.topRight,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Material(
                  elevation: 0,
                  color: colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                    side: BorderSide(color: colors.borderStrong, width: 1),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 440,
                      maxHeight: 290,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (matches.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              'لا توجد أصناف مطابقة — اضغط F3 للبحث المتقدم',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          )
                        else
                          Flexible(
                            child: ListView.builder(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: matches.length,
                              itemBuilder: (_, idx) {
                                final p = matches[idx];
                                final isHighlighted = idx == safeIdx;
                                final u = PurchaseOrderLineFactory
                                    .selectDefaultPurchaseUnit(p);
                                final uomLabel =
                                    PurchaseOrderLineFactory.formatUnitLabel(
                                  u,
                                  unitNamesById: unitNames,
                                );
                                double stockInWh = 0;
                                if (_warehouseId != null) {
                                  for (final ws in p.warehouseStocks) {
                                    if (ws.warehouseId == _warehouseId) {
                                      stockInWh = ws.currentQty;
                                      break;
                                    }
                                  }
                                }
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _pendingProduct = p;
                                      _pendingUnit = u;
                                      _pendingFlavorNote = null;
                                      _omniboxCtrl.text = p.nameAr;
                                      _quickQtyCtrl.text = '1';
                                    });
                                    _hideOmniboxOverlay();
                                    _focusAndSelectQuickQty();
                                  },
                                  child: Container(
                                    color: isHighlighted
                                        ? colors.indigo.tintBg
                                        : null,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                p.nameAr,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.labelMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                'كود ${p.itemCode} • $uomLabel • رصيد: ${WatadProduct.formatNumber(stockInWh, decimals: 0)}',
                                                style: context.tabularStyle(
                                                  textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: colors.textMuted,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${WatadProduct.formatNumber(p.lastOrderCost * u.conversionFactor)} ج.م',
                                          style: context.tabularStyle(
                                            textTheme.labelSmall?.copyWith(
                                              color: colors.indigo.primary,
                                              fontWeight: FontWeight.w700,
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
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.panel,
                            border: Border(
                              top: BorderSide(color: colors.border, width: 1),
                            ),
                          ),
                          child: Text(
                            'عرض أفضل 8 نتائج • اضغط F3 للبحث المتقدم في كل الأصناف',
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_omniboxOverlayEntry!);
  }

  Widget _buildQuickEntryToolbar(
    BuildContext context, {
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
    required List<WatadProduct> allProducts,
    required Map<String, String> unitNames,
    required WatadPartner? selectedSup,
    required WatadWarehouse? selectedWh,
    required List<SupplierShortageSuggestion> shortageSuggestions,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Direct Code / Barcode Input (F2)
          SizedBox(
            width: 280,
            child: CompositedTransformTarget(
              link: _omniboxLayerLink,
              child: Focus(
                onKeyEvent: (_, event) {
                  if (event is KeyDownEvent) {
                    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                      if (_debouncedNameMatches.isNotEmpty) {
                        setState(() {
                          _omniboxHighlightIdx =
                              (_omniboxHighlightIdx + 1) %
                                  _debouncedNameMatches.length;
                        });
                        _omniboxOverlayEntry?.markNeedsBuild();
                        return KeyEventResult.handled;
                      }
                      // Empty F2 -> ArrowDown jumps to first row's orderedQty
                      if (_omniboxCtrl.text.trim().isEmpty &&
                          _lines.isNotEmpty) {
                        _focusGridCell(0, 1);
                        return KeyEventResult.handled;
                      }
                    }
                    if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
                        _debouncedNameMatches.isNotEmpty) {
                      setState(() {
                        _omniboxHighlightIdx =
                            (_omniboxHighlightIdx -
                                    1 +
                                    _debouncedNameMatches.length) %
                                _debouncedNameMatches.length;
                      });
                      _omniboxOverlayEntry?.markNeedsBuild();
                      return KeyEventResult.handled;
                    }
                  }
                  return KeyEventResult.ignored;
                },
                child: WatadTextField(
                  controller: _omniboxCtrl,
                  focusNode: _omniboxFocus,
                  hintText: 'باركود أو كود الصنف...',
                  prefixIcon: const Icon(Icons.qr_code_scanner, size: 17),
                  suffixIcon: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Center(
                      widthFactor: 1,
                      child: _KeycapBadge('F2'),
                    ),
                  ),
                  onChanged: (val) => _onOmniboxChanged(val, allProducts),
                  onSubmitted: (val) =>
                      _handleOmniboxSubmitted(val, allProducts),
                ),
              ),
            ),
          ),

          // Quick Qty (84px)
          SizedBox(
            width: 84,
            child: WatadTextField(
              controller: _quickQtyCtrl,
              focusNode: _quickQtyFocus,
              hintText: 'الكمية',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(
                textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              ],
              onSubmitted: (_) => _commitPendingQuickEntry(),
            ),
          ),

          // Quick Unit Selector
          if (_pendingProduct != null)
            Container(
              height: spacing.controlHeight + 4,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _pendingUnit?.unitId ??
                      _pendingProduct!.units.first.unitId,
                  dropdownColor: colors.panel,
                  style: textTheme.labelSmall,
                  items: [
                    for (final u in _pendingProduct!.units)
                      DropdownMenuItem<String>(
                        value: u.unitId,
                        child: Text(
                          PurchaseOrderLineFactory.formatUnitLabel(
                            u,
                            unitNamesById: unitNames,
                          ),
                        ),
                      ),
                  ],
                  onChanged: (uid) {
                    if (uid == null) return;
                    final matched = _pendingProduct!.units.firstWhere(
                      (u) => u.unitId == uid,
                    );
                    setState(() => _pendingUnit = matched);
                  },
                ),
              ),
            ),

          // Quick Add Button
          FilledButton.icon(
            onPressed: _pendingProduct == null ? null : _commitPendingQuickEntry,
            icon: const Icon(Icons.add, size: 15),
            label: const Text('إضافة'),
          ),

          // Dedicated Advanced Search (F3)
          OutlinedButton.icon(
            onPressed: _openAdvancedSearchDialog,
            icon: const Icon(Icons.search, size: 15),
            label: const Text('بحث متقدم (F3)'),
          ),

          // Power Actions: Pull Shortages
          OutlinedButton.icon(
            onPressed: selectedSup == null || selectedWh == null
                ? null
                : () async {
                    final picked =
                        await showDialog<List<PickedPurchaseProduct>>(
                      context: context,
                      builder: (_) => SupplierShortagesDialog(
                        supplierName: selectedSup.nameAr,
                        warehouseName: selectedWh.name,
                        suggestions: shortageSuggestions,
                      ),
                    );
                    if (picked != null && picked.isNotEmpty) {
                      _recordUndoSnapshot('سحب نواقص المورد (${picked.length})');
                      for (final item in picked) {
                        _addOrMergeProduct(
                          item.product,
                          unit: item.unit,
                          qty: item.quantity,
                          fromShortageDialog: true,
                          recordUndo: false,
                        );
                      }
                    }
                  },
            icon: Icon(
              Icons.warning_amber_rounded,
              size: 15,
              color: shortageSuggestions.isNotEmpty
                  ? colors.amber.primary
                  : colors.textMuted,
            ),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('سحب نواقص المورد'),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: shortageSuggestions.isNotEmpty
                        ? colors.amber.tintBg
                        : colors.panel,
                    border: Border.all(
                      color: shortageSuggestions.isNotEmpty
                          ? colors.amber.tintBorder
                          : colors.border,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${shortageSuggestions.length}',
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        color: shortageSuggestions.isNotEmpty
                            ? colors.amber.primary
                            : colors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Power Actions: Catalog Picker
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDialog<List<PickedPurchaseProduct>>(
                context: context,
                builder: (_) => SupplierCatalogPickerDialog(
                  supplierName: selectedSup?.nameAr,
                  warehouseId: _warehouseId ?? 'wh_2',
                  existingProductIds: {for (final l in _lines) l.productId},
                ),
              );
              if (picked != null && picked.isNotEmpty) {
                _recordUndoSnapshot('إضافة من الكتالوج (${picked.length})');
                for (final item in picked) {
                  _addOrMergeProduct(
                    item.product,
                    unit: item.unit,
                    qty: item.quantity,
                    recordUndo: false,
                  );
                }
              }
            },
            icon: const Icon(Icons.grid_view_outlined, size: 15),
            label: const Text('كتالوج المورد'),
          ),

          // Power Actions: + New Product MDI Tab
          OutlinedButton.icon(
            onPressed: () =>
                ref.read(workspaceProvider.notifier).openProductEditorTab(),
            icon: const Icon(Icons.add_box_outlined, size: 15),
            label: const Text('+ صنف جديد'),
          ),
        ],
      ),
    );
  }

  Widget _buildLinesGrid(
    BuildContext context, {
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
    required List<WatadProduct> allProducts,
    required Map<String, String> unitNames,
    required WatadPartner? selectedSup,
    required WatadWarehouse? selectedWh,
    required List<SupplierShortageSuggestion> shortageSuggestions,
  }) {
    if (_lines.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Container(
            padding: const EdgeInsets.all(20),
            constraints: const BoxConstraints(maxWidth: 540),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.playlist_add_outlined,
                  size: 36,
                  color: colors.textMuted,
                ),
                const SizedBox(height: 10),
                Text(
                  'لم تتم إضافة أي أصناف لأمر الشراء بعد',
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'امسح الباركود في F2 أو اضغط F3 للبحث بالاسم أو اسحب نواقص المورد.',
                  style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: 14),
                if (!_isReadOnly)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.qr_code_scanner, size: 15),
                        label: const Text('اضغط F2 للباركود والكود'),
                        onPressed: _focusOmniboxSelectAll,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.search, size: 15),
                        label: const Text('بحث متقدم (F3)'),
                        onPressed: _openAdvancedSearchDialog,
                      ),
                      if (selectedSup != null && selectedWh != null)
                        ActionChip(
                          avatar: Icon(
                            Icons.warning_amber_rounded,
                            size: 15,
                            color: colors.amber.primary,
                          ),
                          label: Text(
                            'سحب نواقص المورد (${shortageSuggestions.length})',
                          ),
                          onPressed: () async {
                            final picked =
                                await showDialog<List<PickedPurchaseProduct>>(
                              context: context,
                              builder: (_) => SupplierShortagesDialog(
                                supplierName: selectedSup.nameAr,
                                warehouseName: selectedWh.name,
                                suggestions: shortageSuggestions,
                              ),
                            );
                            if (picked != null && picked.isNotEmpty) {
                              _recordUndoSnapshot(
                                'سحب نواقص المورد (${picked.length})',
                              );
                              for (final item in picked) {
                                _addOrMergeProduct(
                                  item.product,
                                  unit: item.unit,
                                  qty: item.quantity,
                                  fromShortageDialog: true,
                                  recordUndo: false,
                                );
                              }
                            }
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tableWidth =
                constraints.maxWidth > 1430 ? constraints.maxWidth : 1430.0;
            return Scrollbar(
              controller: _gridHScroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _gridHScroll,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableWidth,
                  child: Column(
                    children: [
                      // Sticky Header
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: colors.panel,
                          border: Border(
                            bottom: BorderSide(color: colors.border, width: 1),
                          ),
                        ),
                        child: const Row(
                          children: [
                            SizedBox(width: 32, child: _GridHeader('#')),
                            SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: _GridHeader('الصنف والكود'),
                            ),
                            SizedBox(width: 8),
                            SizedBox(width: 130, child: _GridHeader('الوحدة')),
                            SizedBox(width: 8),
                            SizedBox(width: 74, child: _GridHeader('الكمية')),
                            SizedBox(width: 8),
                            SizedBox(width: 68, child: _GridHeader('بونص')),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 104,
                              child: _GridHeader('سعر الوحدة'),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: _GridHeader('سعر البيع'),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: _GridHeader('هامش الربح'),
                            ),
                            SizedBox(width: 8),
                            SizedBox(width: 64, child: _GridHeader('خصم %')),
                            SizedBox(width: 8),
                            SizedBox(width: 64, child: _GridHeader('ضريبة %')),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 92,
                              child: _GridHeader('صافي القطعة'),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 106,
                              child: _GridHeader('الإجمالي', endAlign: true),
                            ),
                            SizedBox(width: 8),
                            SizedBox(
                              width: 96,
                              child: _GridHeader('إجراءات', center: true),
                            ),
                          ],
                        ),
                      ),

                      // Rows
                      Expanded(
                        child: Scrollbar(
                          controller: _gridVScroll,
                          thumbVisibility: true,
                          child: ListView.separated(
                            controller: _gridVScroll,
                            itemCount: _lines.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              color: colors.border,
                            ),
                            itemBuilder: (context, index) {
                              return _buildLineRow(
                                context,
                                index: index,
                                line: _lines[index],
                                colors: colors,
                                textTheme: textTheme,
                                allProducts: allProducts,
                                unitNames: unitNames,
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

  Widget _buildLineRow(
    BuildContext context, {
    required int index,
    required PurchaseOrderLine line,
    required WatadColors colors,
    required TextTheme textTheme,
    required List<WatadProduct> allProducts,
    required Map<String, String> unitNames,
  }) {
    final ctrls = _rowCtrls.putIfAbsent(
      line.lineId,
      () => _LineRowControllers(line),
    );
    final isHighlighted = _lastHighlightedLineId == line.lineId;

    WatadProduct? product;
    for (final p in allProducts) {
      if (p.id == line.productId) {
        product = p;
        break;
      }
    }

    double stockInWh = 0;
    double minStock = 0;
    double criticalStock = 0;
    if (product != null && _warehouseId != null) {
      for (final ws in product.warehouseStocks) {
        if (ws.warehouseId == _warehouseId) {
          stockInWh = ws.currentQty;
          minStock = ws.minStock;
          criticalStock = ws.criticalStock;
          break;
        }
      }
    }
    final stockPal = stockInWh <= criticalStock && criticalStock > 0
        ? colors.rose
        : (stockInWh <= minStock && minStock > 0
            ? colors.amber
            : colors.emerald);

    final variance = line.costVariancePercent;
    final hasVariance = variance != null && variance.abs() >= 0.5;
    final varPal =
        variance != null && variance > 0.5 ? colors.rose : colors.emerald;

    final marginPct = line.profitMarginPercent;
    final marginPal = line.isSellingBelowCost
        ? colors.rose
        : (marginPct < 10 ? colors.amber : colors.emerald);

    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            HardwareKeyboard.instance.isControlPressed &&
            event.logicalKey == LogicalKeyboardKey.delete) {
          _deleteLineAt(index);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        color: isHighlighted ? colors.teal.tintBg : null,
        child: Row(
          children: [
            // #
            SizedBox(
              width: 32,
              child: Text(
                '${index + 1}',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // الصنف والكود
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: line.productName,
                    child: Text(
                      line.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        line.productCode,
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: stockPal.tintBg,
                          border: Border.all(color: stockPal.tintBorder),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'رصيد المخزن: ${WatadProduct.formatNumber(stockInWh, decimals: 0)}',
                          style: context.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: stockPal.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      if (line.lineNote != null && line.lineNote!.isNotEmpty)
                        Text(
                          line.lineNote!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.blue.primary,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // الوحدة (col 0)
            SizedBox(
              width: 130,
              child: product == null || _isReadOnly
                  ? Text(
                      line.unitName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall,
                    )
                  : Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: colors.canvas,
                        border: Border.all(color: colors.border, width: 1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          focusNode: ctrls.focusNodes[0],
                          value: product.units.any((u) => u.unitId == line.unitId)
                              ? line.unitId
                              : product.units.first.unitId,
                          isExpanded: true,
                          dropdownColor: colors.panel,
                          style: textTheme.labelSmall,
                          items: [
                            for (final u in product.units)
                              DropdownMenuItem<String>(
                                value: u.unitId,
                                child: Text(
                                  PurchaseOrderLineFactory.formatUnitLabel(
                                    u,
                                    unitNamesById: unitNames,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (uid) {
                            if (uid == null) return;
                            _recordUndoSnapshot('تغيير وحدة ${line.productName}');
                            final newUom = product!.units.firstWhere(
                              (u) => u.unitId == uid,
                            );
                            final updated =
                                PurchaseOrderLineFactory.recalculateForUomChange(
                              line,
                              product,
                              newUom,
                              unitNamesById: unitNames,
                            );
                            setState(() {
                              _lines[index] = updated;
                              ctrls.syncFromLine(updated);
                              _isDirty = true;
                            });
                          },
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 8),

            // الكمية (col 1)
            SizedBox(
              width: 74,
              child: _InlineNumberCell(
                controller: ctrls.qty,
                focusNode: ctrls.focusNodes[1],
                readOnly: _isReadOnly,
                hasError: line.orderedQty <= 0,
                onNavigateNext: () => _moveCellForward(index, 1),
                onNavigatePrev: () => _moveCellBackward(index, 1),
                onNavigateUp: () => _focusGridCell(index - 1, 1),
                onNavigateDown: () => _focusGridCell(index + 1, 1),
                onChanged: (v) {
                  final parsed = double.tryParse(v) ?? 0;
                  setState(() {
                    _lines[index] = line.copyWith(orderedQty: parsed);
                    _isDirty = true;
                  });
                },
              ),
            ),
            const SizedBox(width: 8),

            // بونص (col 2)
            SizedBox(
              width: 68,
              child: _InlineNumberCell(
                controller: ctrls.bonus,
                focusNode: ctrls.focusNodes[2],
                readOnly: _isReadOnly,
                tintColor: line.bonusQty > 0 ? colors.teal.tintBg : null,
                onNavigateNext: () => _moveCellForward(index, 2),
                onNavigatePrev: () => _moveCellBackward(index, 2),
                onNavigateUp: () => _focusGridCell(index - 1, 2),
                onNavigateDown: () => _focusGridCell(index + 1, 2),
                onChanged: (v) {
                  final parsed = double.tryParse(v) ?? 0;
                  setState(() {
                    _lines[index] = line.copyWith(bonusQty: parsed);
                    _isDirty = true;
                  });
                },
              ),
            ),
            const SizedBox(width: 8),

            // سعر الوحدة (col 3) + Price Variance Pill
            SizedBox(
              width: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InlineNumberCell(
                    controller: ctrls.cost,
                    focusNode: ctrls.focusNodes[3],
                    readOnly: _isReadOnly,
                    onNavigateNext: () => _moveCellForward(index, 3),
                    onNavigatePrev: () => _moveCellBackward(index, 3),
                    onNavigateUp: () => _focusGridCell(index - 1, 3),
                    onNavigateDown: () => _focusGridCell(index + 1, 3),
                    onChanged: (v) {
                      final parsed = double.tryParse(v) ?? 0;
                      setState(() {
                        _lines[index] = line.copyWith(unitCost: parsed);
                        _isDirty = true;
                      });
                    },
                  ),
                  if (hasVariance) ...[
                    const SizedBox(height: 2),
                    Tooltip(
                      message:
                          'آخر تكلفة صافية: ${WatadProduct.formatNumber(line.lastNetCostSnapshot)} ج.م',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: varPal.tintBg,
                          border: Border.all(color: varPal.tintBorder),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          '${variance > 0 ? '+' : ''}${variance.toStringAsFixed(1)}%',
                          style: context.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: varPal.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),

            // سعر البيع (col 4)
            SizedBox(
              width: 96,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InlineNumberCell(
                    controller: ctrls.sellingPrice,
                    focusNode: ctrls.focusNodes[4],
                    readOnly: _isReadOnly,
                    onNavigateNext: () => _moveCellForward(index, 4),
                    onNavigatePrev: () => _moveCellBackward(index, 4),
                    onNavigateUp: () => _focusGridCell(index - 1, 4),
                    onNavigateDown: () => _focusGridCell(index + 1, 4),
                    onChanged: (v) {
                      final parsed = double.tryParse(v) ?? 0;
                      setState(() {
                        _lines[index] = line.copyWith(sellingPrice: parsed);
                        _isDirty = true;
                      });
                    },
                  ),
                  if (line.hasSellingPriceChanged) ...[
                    const SizedBox(height: 2),
                    Tooltip(
                      message:
                          'تعديل عن سعر الكتالوج: ${WatadProduct.formatNumber(line.catalogSellingPriceSnapshot)} ج.م',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.blue.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'معدّل',
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.blue.primary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),

            // هامش الربح (Read-only computed)
            SizedBox(
              width: 96,
              child: Tooltip(
                message:
                    'سعر البيع (${WatadProduct.formatNumber(line.sellingPrice)} ج.م) - صافي تكلفة القطعة (${WatadProduct.formatNumber(line.effectivePieceNetCost)} ج.م شامل البونص والخصم والضريبة)',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: marginPal.tintBg,
                    border: Border.all(color: marginPal.tintBorder, width: 1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        line.isSellingBelowCost
                            ? 'خسارة ${marginPct.toStringAsFixed(1)}%'
                            : '${marginPct.toStringAsFixed(1)}%',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: marginPal.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${line.pieceProfit >= 0 ? '+' : ''}${WatadProduct.formatNumber(line.pieceProfit)} ج.م',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: colors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // خصم % (col 5)
            SizedBox(
              width: 64,
              child: _InlineNumberCell(
                controller: ctrls.discount,
                focusNode: ctrls.focusNodes[5],
                readOnly: _isReadOnly,
                onNavigateNext: () => _moveCellForward(index, 5),
                onNavigatePrev: () => _moveCellBackward(index, 5),
                onNavigateUp: () => _focusGridCell(index - 1, 5),
                onNavigateDown: () => _focusGridCell(index + 1, 5),
                onChanged: (v) {
                  final parsed = (double.tryParse(v) ?? 0).clamp(0.0, 100.0);
                  setState(() {
                    _lines[index] = line.copyWith(lineDiscountPercent: parsed);
                    _isDirty = true;
                  });
                },
              ),
            ),
            const SizedBox(width: 8),

            // ضريبة % (col 6)
            SizedBox(
              width: 64,
              child: _InlineNumberCell(
                controller: ctrls.tax,
                focusNode: ctrls.focusNodes[6],
                readOnly: _isReadOnly,
                onNavigateNext: () => _moveCellForward(index, 6),
                onNavigatePrev: () => _moveCellBackward(index, 6),
                onNavigateUp: () => _focusGridCell(index - 1, 6),
                onNavigateDown: () => _focusGridCell(index + 1, 6),
                onChanged: (v) {
                  final parsed = (double.tryParse(v) ?? 0).clamp(0.0, 100.0);
                  setState(() {
                    _lines[index] = line.copyWith(taxPercent: parsed);
                    _isDirty = true;
                  });
                },
              ),
            ),
            const SizedBox(width: 8),

            // صافي القطعة
            SizedBox(
              width: 92,
              child: Tooltip(
                message: 'صافي تكلفة القطعة الواحدة بعد البونص والخصم والضريبة',
                child: Text(
                  '${WatadProduct.formatNumber(line.effectivePieceNetCost)} ج.م',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(color: colors.textSecondary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // الإجمالي
            SizedBox(
              width: 106,
              child: Text(
                '${WatadProduct.formatNumber(line.netTotal)} ج.م',
                textAlign: TextAlign.end,
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // إجراءات
            SizedBox(
              width: 96,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'ملاحظة البند',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: Icon(
                      Icons.comment_outlined,
                      size: 16,
                      color: (line.lineNote != null && line.lineNote!.isNotEmpty)
                          ? colors.blue.primary
                          : colors.textMuted,
                    ),
                    onPressed: _isReadOnly
                        ? null
                        : () async {
                            final note = await showPurchaseLineNoteDialog(
                              context,
                              productName: line.productName,
                              initialNote: line.lineNote,
                            );
                            if (note != null && mounted) {
                              _recordUndoSnapshot('تعديل ملاحظة ${line.productName}');
                              setState(() {
                                _lines[index] = PurchaseOrderLine(
                                  lineId: line.lineId,
                                  productId: line.productId,
                                  productCode: line.productCode,
                                  productName: line.productName,
                                  primaryBarcode: line.primaryBarcode,
                                  unitId: line.unitId,
                                  unitName: line.unitName,
                                  conversionFactor: line.conversionFactor,
                                  orderedQty: line.orderedQty,
                                  bonusQty: line.bonusQty,
                                  receivedQty: line.receivedQty,
                                  receivedBonusQty: line.receivedBonusQty,
                                  unitCost: line.unitCost,
                                  lastNetCostSnapshot: line.lastNetCostSnapshot,
                                  sellingPrice: line.sellingPrice,
                                  catalogSellingPriceSnapshot:
                                      line.catalogSellingPriceSnapshot,
                                  lineDiscountPercent: line.lineDiscountPercent,
                                  taxPercent: line.taxPercent,
                                  lineNote: note.isEmpty ? null : note,
                                );
                                _isDirty = true;
                              });
                            }
                          },
                  ),
                  IconButton(
                    tooltip: 'حذف البند (Ctrl+Delete)',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: _isReadOnly ? colors.textMuted : colors.rose.primary,
                    ),
                    onPressed: _isReadOnly ? null : () => _deleteLineAt(index),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSummaryBar(
    BuildContext context, {
    required WatadColors colors,
    required WatadSpacing spacing,
    required TextTheme textTheme,
  }) {
    final alerts = _priceAlertsCount;
    return Container(
      key: const Key('po_editor_bottom_summary_footer'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showHints = constraints.maxWidth >= 1360;
          final startGroup = Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'البنود: ${_lines.length}',
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text('•', style: TextStyle(color: colors.textMuted)),
              Text(
                'المطلوب: ${_fmtQty(_totalOrderedQty)}',
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text('•', style: TextStyle(color: colors.textMuted)),
              Text(
                'البونص: +${_fmtQty(_totalBonusQty)}',
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(
                    color: colors.teal.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (alerts > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.amber.tintBg,
                    border: Border.all(color: colors.amber.tintBorder),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'تنبيهات سعر: $alerts',
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        color: colors.amber.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (showHints) ...[
                const SizedBox(width: 4),
                Text(
                  'F1 المورد • F2 الصنف • F3 بحث • Ctrl+Z تراجع • Ctrl+S مسودة',
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ],
            ],
          );

          final endGroup = Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'خصم الأمر:',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  WatadUnifiedDiscountField(
                    controller: _headerDiscountCtrl,
                    discountType: _headerDiscountType,
                    readOnly: _isReadOnly,
                    onTypeChanged: (mode) {
                      _recordUndoSnapshot('تغيير نوع خصم الأمر');
                      setState(() {
                        _headerDiscountType = mode;
                        _isDirty = true;
                      });
                    },
                    onValueChanged: (_) => setState(() => _isDirty = true),
                  ),
                ],
              ),
              _SummaryPill(
                label: 'قبل الخصم',
                value:
                    '${WatadProduct.formatNumber(_linesGrossSubtotal)} ج.م',
              ),
              _SummaryPill(
                label: 'الخصم',
                value: '${WatadProduct.formatNumber(_totalDiscounts)} ج.م',
              ),
              _SummaryPill(
                label: 'الضريبة',
                value: '${WatadProduct.formatNumber(_totalTax)} ج.م',
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.indigo.tintBg,
                  border: Border.all(
                    color: colors.indigo.tintBorder,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'الإجمالي الصافي: ',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.indigo.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${WatadProduct.formatNumber(_draftNetTotal)} ج.م',
                      style: context.tabularStyle(
                        textTheme.titleSmall?.copyWith(
                          color: colors.indigo.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          if (constraints.maxWidth >= 1100) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                startGroup,
                const SizedBox(width: 16),
                Flexible(child: endGroup),
              ],
            );
          }

          return Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              startGroup,
              endGroup,
            ],
          );
        },
      ),
    );
  }

  WatadSemanticPalette _statusColor(
    WatadColors colors,
    PurchaseOrderStatus status,
  ) {
    return switch (status) {
      PurchaseOrderStatus.draft => colors.indigo,
      PurchaseOrderStatus.sent => colors.blue,
      PurchaseOrderStatus.partiallyReceived => colors.amber,
      PurchaseOrderStatus.received => colors.emerald,
      PurchaseOrderStatus.closedShort => colors.teal,
      PurchaseOrderStatus.cancelled => colors.rose,
    };
  }
}

class _KeycapBadge extends StatelessWidget {
  const _KeycapBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: context.tabularStyle(
          textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: colors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _GridHeader extends StatelessWidget {
  const _GridHeader(this.title, {this.endAlign = false, this.center = false});

  final String title;
  final bool endAlign;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Text(
      title,
      textAlign: center
          ? TextAlign.center
          : (endAlign ? TextAlign.end : TextAlign.start),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.labelSmall?.copyWith(
        color: colors.textSecondary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _InlineNumberCell extends StatefulWidget {
  const _InlineNumberCell({
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.readOnly = false,
    this.hasError = false,
    this.tintColor,
    this.onNavigateNext,
    this.onNavigatePrev,
    this.onNavigateUp,
    this.onNavigateDown,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final bool readOnly;
  final bool hasError;
  final Color? tintColor;
  final VoidCallback? onNavigateNext;
  final VoidCallback? onNavigatePrev;
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;

  @override
  State<_InlineNumberCell> createState() => _InlineNumberCellState();
}

class _InlineNumberCellState extends State<_InlineNumberCell> {
  FocusNode? _ownedFocusNode;

  FocusNode get _effectiveFocus => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocusNode = FocusNode();
    }
    _effectiveFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_effectiveFocus.hasFocus && !widget.readOnly) {
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    }
  }

  @override
  void dispose() {
    _effectiveFocus.removeListener(_onFocusChange);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: 34,
      child: Focus(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent) {
            final shift = HardwareKeyboard.instance.isShiftPressed;
            if (event.logicalKey == LogicalKeyboardKey.tab) {
              if (shift) {
                widget.onNavigatePrev?.call();
              } else {
                widget.onNavigateNext?.call();
              }
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
              widget.onNavigateDown?.call();
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
              widget.onNavigateUp?.call();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: TextField(
          controller: widget.controller,
          focusNode: _effectiveFocus,
          readOnly: widget.readOnly,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
          ],
          onChanged: widget.onChanged,
          onSubmitted: (_) => widget.onNavigateNext?.call(),
          style: context.tabularStyle(
            textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 8,
            ),
            filled: true,
            fillColor: widget.tintColor ??
                (widget.readOnly ? colors.panel : colors.canvas),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: BorderSide(
                color: widget.hasError ? colors.rose.primary : colors.border,
                width: 1,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: BorderSide(
                color: widget.hasError ? colors.rose.primary : colors.border,
                width: 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: BorderSide(
                color: widget.hasError ? colors.rose.primary : colors.accent,
                width: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '$label: $value',
        style: context.tabularStyle(
          textTheme.labelSmall?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
