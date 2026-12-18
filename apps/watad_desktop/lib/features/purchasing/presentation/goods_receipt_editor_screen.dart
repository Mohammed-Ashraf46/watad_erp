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
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../models/goods_receipt_models.dart';
import '../models/purchase_order_models.dart';
import '../providers/goods_receipts_provider.dart';
import '../providers/purchase_orders_provider.dart';
import '../utils/goods_receipt_engine.dart';
import '../utils/purchase_order_line_factory.dart';
import 'widgets/import_purchase_orders_to_grn_dialog.dart';
import 'widgets/product_advanced_search_dialog.dart';
import 'widgets/purchase_order_editor_dialogs.dart';
import 'widgets/rejected_item_reason_dialog.dart';
import 'widgets/watad_floating_toast.dart';
import 'widgets/watad_supplier_picker_field.dart';

@immutable
class _GrnUndoSnapshot {
  const _GrnUndoSnapshot({required this.lines});
  final List<GoodsReceiptLine> lines;
}

class _GrnRowControllers {
  _GrnRowControllers(GoodsReceiptLine line)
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
        rejectedCtrl = TextEditingController(
          text: line.rejectedQty % 1 == 0
              ? line.rejectedQty.toStringAsFixed(0)
              : line.rejectedQty.toStringAsFixed(2),
        ),
        costCtrl = TextEditingController(
          text: line.provisionalUnitCost.toStringAsFixed(2),
        ),
        uomFocus = FocusNode(),
        qtyFocus = FocusNode(),
        bonusFocus = FocusNode(),
        rejectedFocus = FocusNode(),
        costFocus = FocusNode();

  final TextEditingController qtyCtrl;
  final TextEditingController bonusCtrl;
  final TextEditingController rejectedCtrl;
  final TextEditingController costCtrl;

  final FocusNode uomFocus;
  final FocusNode qtyFocus;
  final FocusNode bonusFocus;
  final FocusNode rejectedFocus;
  final FocusNode costFocus;

  List<FocusNode> cellNodes(bool isBlind) => isBlind
      ? [uomFocus, qtyFocus, bonusFocus, rejectedFocus]
      : [uomFocus, qtyFocus, bonusFocus, rejectedFocus, costFocus];

  void syncFromLine(GoodsReceiptLine line) {
    qtyCtrl.text = line.receivedQty % 1 == 0
        ? line.receivedQty.toStringAsFixed(0)
        : line.receivedQty.toStringAsFixed(2);
    bonusCtrl.text = line.bonusQty % 1 == 0
        ? line.bonusQty.toStringAsFixed(0)
        : line.bonusQty.toStringAsFixed(2);
    rejectedCtrl.text = line.rejectedQty % 1 == 0
        ? line.rejectedQty.toStringAsFixed(0)
        : line.rejectedQty.toStringAsFixed(2);
    costCtrl.text = line.provisionalUnitCost.toStringAsFixed(2);
  }

  void dispose() {
    qtyCtrl.dispose();
    bonusCtrl.dispose();
    rejectedCtrl.dispose();
    costCtrl.dispose();
    uomFocus.dispose();
    qtyFocus.dispose();
    bonusFocus.dispose();
    rejectedFocus.dispose();
    costFocus.dispose();
  }
}

/// Rapid-entry, keyboard-first Goods Receipt Note (`سند التوريد المخزني`)
/// supporting Blind Receiving Mode, door rejections, expiry/batch tracking,
/// Push from PO, and Multi-PO Pull.
class GoodsReceiptEditorScreen extends ConsumerStatefulWidget {
  const GoodsReceiptEditorScreen({
    super.key,
    this.tabId,
    this.grnId,
    this.sourcePurchaseOrderId,
  });

  final String? tabId;
  final String? grnId;
  final String? sourcePurchaseOrderId;

  @override
  ConsumerState<GoodsReceiptEditorScreen> createState() =>
      _GoodsReceiptEditorScreenState();
}

class _GoodsReceiptEditorScreenState
    extends ConsumerState<GoodsReceiptEditorScreen> {
  static const int _maxUndoDepth = 30;

  String? _activeGrnId;
  int _sequenceNumber = 0;
  GoodsReceiptOrigin _origin = GoodsReceiptOrigin.manualGrn;
  GoodsReceiptStatus _status = GoodsReceiptStatus.draft;
  String? _supplierId;
  String? _warehouseId;
  DateTime _receiptDate = DateTime.now();
  List<String> _linkedPurchaseOrderIds = [];
  List<String> _linkedPurchaseOrderCodes = [];
  List<String> _linkedInvoiceIds = [];
  List<String> _linkedInvoiceCodes = [];
  String? _postedBy;
  DateTime? _postedAt;
  String? _cancellationReason;

  List<GoodsReceiptLine> _lines = [];
  final Map<String, _GrnRowControllers> _rowCtrls = {};
  final List<_GrnUndoSnapshot> _undoStack = [];
  final List<_GrnUndoSnapshot> _redoStack = [];
  bool _isDirty = false;
  bool _isHeaderExpanded = true;
  String? _validationError;

  String? _quickSelectedUnitId;
  List<WatadProduct> _nameSuggestions = const [];
  Timer? _suggestDebounce;

  final TextEditingController _supplierSearchCtrl = TextEditingController();
  final TextEditingController _deliveryNoteCtrl = TextEditingController();
  final TextEditingController _driverCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _quickCodeCtrl = TextEditingController();
  final TextEditingController _quickQtyCtrl = TextEditingController(text: '1');

  final FocusNode _supplierFocus = FocusNode();
  final FocusNode _deliveryNoteFocus = FocusNode();
  final FocusNode _quickCodeFocus = FocusNode();
  final ScrollController _gridVerticalCtrl = ScrollController();
  final ScrollController _gridHorizontalCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  bool get _isReadOnly => _status != GoodsReceiptStatus.draft;

  @override
  void initState() {
    super.initState();
    _hydrateInitialState();
    HardwareKeyboard.instance.addHandler(_handleGlobalHardwareKey);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_isReadOnly) {
        if (widget.sourcePurchaseOrderId != null) {
          _deliveryNoteFocus.requestFocus();
        } else if (widget.grnId == null) {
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
    _deliveryNoteCtrl.dispose();
    _driverCtrl.dispose();
    _notesCtrl.dispose();
    _quickCodeCtrl.dispose();
    _quickQtyCtrl.dispose();
    _supplierFocus.dispose();
    _deliveryNoteFocus.dispose();
    _quickCodeFocus.dispose();
    _gridVerticalCtrl.dispose();
    _gridHorizontalCtrl.dispose();
    for (final c in _rowCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _hydrateInitialState() {
    final grns = ref.read(goodsReceiptsProvider);
    final warehouses = ref.read(warehousesProvider);
    final products = ref.read(productsProvider).products;

    if (widget.grnId != null) {
      final existing = grns.cast<GoodsReceiptNote?>().firstWhere(
            (g) => g?.id == widget.grnId,
            orElse: () => null,
          );
      if (existing != null) {
        _activeGrnId = existing.id;
        _sequenceNumber = existing.sequenceNumber;
        _origin = existing.origin;
        _status = existing.status;
        _supplierId = existing.supplierId;
        _supplierSearchCtrl.text = existing.supplierNameSnapshot;
        _warehouseId = existing.warehouseId;
        _receiptDate = existing.receiptDate;
        _deliveryNoteCtrl.text = existing.deliveryNoteNumber ?? '';
        _driverCtrl.text = existing.driverOrVehicleNote ?? '';
        _notesCtrl.text = existing.notes;
        _linkedPurchaseOrderIds = List.of(existing.linkedPurchaseOrderIds);
        _linkedPurchaseOrderCodes = List.of(existing.linkedPurchaseOrderCodes);
        _linkedInvoiceIds = List.of(existing.linkedInvoiceIds);
        _linkedInvoiceCodes = List.of(existing.linkedInvoiceCodes);
        _postedBy = existing.postedBy;
        _postedAt = existing.postedAt;
        _cancellationReason = existing.cancellationReason;
        _lines = List.of(existing.lines);
        for (final l in _lines) {
          _rowCtrls[l.lineId] = _GrnRowControllers(l);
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
        _lines = GoodsReceiptEngine.buildDraftLinesFromPurchaseOrder(
          po,
          products,
        );
        for (final l in _lines) {
          _rowCtrls[l.lineId] = _GrnRowControllers(l);
        }
        _isDirty = true;
        return;
      }
    }

    final defaultWh = warehouses.cast<WatadWarehouse?>().firstWhere(
          (w) => w != null && w.isActive && w.isDefaultPurchase,
          orElse: () => warehouses.isNotEmpty ? warehouses.first : null,
        );
    _warehouseId = defaultWh?.id;
  }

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
      _postGrn();
      return true;
    }
    return false;
  }

  void _pushUndo() {
    _undoStack.add(_GrnUndoSnapshot(lines: List.of(_lines)));
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_GrnUndoSnapshot(lines: List.of(_lines)));
    final snap = _undoStack.removeLast();
    setState(() {
      _lines = List.of(snap.lines);
      _syncRowControllersMap();
      _isDirty = true;
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_GrnUndoSnapshot(lines: List.of(_lines)));
    final snap = _redoStack.removeLast();
    setState(() {
      _lines = List.of(snap.lines);
      _syncRowControllersMap();
      _isDirty = true;
    });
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
        _rowCtrls[l.lineId] = _GrnRowControllers(l);
      } else {
        ctrl.syncFromLine(l);
      }
    }
  }

  void _addProductToGrn(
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
      final existingIdx = _lines.indexWhere(
        (l) =>
            l.productId == product.id &&
            l.unitId == unit.unitId &&
            l.sourcePurchaseOrderId == null,
      );
      if (existingIdx >= 0) {
        final existing = _lines[existingIdx];
        final updated = existing.copyWith(receivedQty: existing.receivedQty + qty);
        _lines[existingIdx] = updated;
        _rowCtrls[updated.lineId]?.syncFromLine(updated);
      } else {
        final cost =
            (product.lastNetCost > 0 ? product.lastNetCost : product.averageCost) *
                factor;
        final newLine = GoodsReceiptLine(
          lineId:
              'grnl_${DateTime.now().microsecondsSinceEpoch}_${_lines.length + 1}',
          productId: product.id,
          productCode: product.itemCode,
          productName: product.nameAr,
          primaryBarcode:
              unit.barcodes.isNotEmpty ? unit.barcodes.first.barcode : null,
          unitId: unit.unitId,
          unitName: label,
          conversionFactor: factor,
          receivedQty: qty,
          provisionalUnitCost: cost > 0 ? cost : 0,
          lineNote: flavorLabel != null ? 'نكهة: $flavorLabel' : null,
        );
        _lines.add(newLine);
        _rowCtrls[newLine.lineId] = _GrnRowControllers(newLine);
      }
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

    final index = ProductFastIndex.fromProducts(
      ref.read(productsProvider).products,
    );
    final qty =
        math.max(0.001, double.tryParse(_quickQtyCtrl.text.trim()) ?? 1);

    final exact = index.lookupExact(query);
    if (exact != null) {
      ProductUnitConfig? uOverride = exact.matchedUnit;
      if (_quickSelectedUnitId != null) {
        uOverride = exact.product.units.cast<ProductUnitConfig?>().firstWhere(
              (u) => u?.unitId == _quickSelectedUnitId,
              orElse: () => exact.matchedUnit,
            );
      }
      _addProductToGrn(
        exact.product,
        unitOverride: uOverride,
        qty: qty,
        flavorLabel: exact.matchedFlavorLabel,
      );
      return;
    }

    final suggestions = index.searchByName(query, limit: 8);
    if (suggestions.length == 1) {
      _addProductToGrn(suggestions.first, qty: qty);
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
    if (picked != null && mounted) _addProductToGrn(picked);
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
      _addProductToGrn(
        item.product,
        unitOverride: item.unit,
        qty: item.quantity,
      );
    }
  }

  Future<void> _openMultiPoPull() async {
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
      builder: (_) => ImportPurchaseOrdersToGrnDialog(
        supplierId: sup.id,
        supplierName: sup.nameAr,
        alreadyImportedPoIds: _linkedPurchaseOrderIds.toSet(),
      ),
    );
    if (selectedPos == null || selectedPos.isEmpty || !mounted) return;

    final products = ref.read(productsProvider).products;
    _pushUndo();
    var count = 0;
    setState(() {
      for (final po in selectedPos) {
        final newLines =
            GoodsReceiptEngine.buildDraftLinesFromPurchaseOrder(po, products);
        for (final nl in newLines) {
          _lines.add(nl);
          _rowCtrls[nl.lineId] = _GrnRowControllers(nl);
          count++;
        }
        if (!_linkedPurchaseOrderIds.contains(po.id)) {
          _linkedPurchaseOrderIds.add(po.id);
        }
        if (!_linkedPurchaseOrderCodes.contains(po.code)) {
          _linkedPurchaseOrderCodes.add(po.code);
        }
      }
      _isDirty = true;
      _validationError = null;
    });

    _toast.show(
      context,
      message: 'تم استيراد $count بند من ${selectedPos.length} أمر شراء.',
      tone: WatadToastTone.success,
    );
  }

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

  GoodsReceiptNote _buildModel() {
    final partners = ref.read(partnersProvider);
    final warehouses = ref.read(warehousesProvider);
    final sup = _selectedSupplier(partners);
    final wh = _selectedWarehouse(warehouses);

    return GoodsReceiptNote(
      id: _activeGrnId ?? '',
      sequenceNumber: _sequenceNumber,
      origin: _origin,
      status: _status,
      supplierId: sup?.id ?? '',
      supplierCodeSnapshot: sup?.code ?? '',
      supplierNameSnapshot: sup?.nameAr ?? '',
      warehouseId: wh?.id ?? '',
      warehouseNameSnapshot: wh?.name ?? '',
      receiptDate: _receiptDate,
      deliveryNoteNumber: _deliveryNoteCtrl.text.trim().isEmpty
          ? null
          : _deliveryNoteCtrl.text.trim(),
      driverOrVehicleNote:
          _driverCtrl.text.trim().isEmpty ? null : _driverCtrl.text.trim(),
      linkedPurchaseOrderIds: _linkedPurchaseOrderIds,
      linkedPurchaseOrderCodes: _linkedPurchaseOrderCodes,
      linkedInvoiceIds: _linkedInvoiceIds,
      linkedInvoiceCodes: _linkedInvoiceCodes,
      notes: _notesCtrl.text.trim(),
      lines: _lines,
    );
  }

  void _saveDraft() {
    if (_supplierId == null || _warehouseId == null) {
      setState(
        () => _validationError = 'يرجى تحديد المورد والمخزن المستلم قبل الحفظ.',
      );
      return;
    }
    final saved =
        ref.read(goodsReceiptsProvider.notifier).saveDraft(_buildModel());
    setState(() {
      _activeGrnId = saved.id;
      _sequenceNumber = saved.sequenceNumber;
      _status = saved.status;
      _isDirty = false;
      _validationError = null;
    });
    _toast.show(
      context,
      message: 'تم حفظ مسودة سند التوريد ${saved.code}.',
      tone: WatadToastTone.success,
    );
  }

  void _postGrn() {
    if (_supplierId == null) {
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
        () => _validationError = 'يرجى إضافة صنف واحد على الأقل لسند التوريد.',
      );
      _quickCodeFocus.requestFocus();
      return;
    }
    final hasAnyAccepted =
        _lines.any((l) => l.receivedQty > 0 || l.bonusQty > 0);
    if (!hasAnyAccepted) {
      setState(
        () => _validationError =
            'يجب أن تحتوي الفحصية على كمية مقبولة واحدة على الأقل.',
      );
      return;
    }

    final posted =
        ref.read(goodsReceiptsProvider.notifier).postGrn(_buildModel());
    setState(() {
      _activeGrnId = posted.id;
      _sequenceNumber = posted.sequenceNumber;
      _status = posted.status;
      _postedBy = posted.postedBy;
      _postedAt = posted.postedAt;
      _lines = posted.lines;
      _syncRowControllersMap();
      _isDirty = false;
      _validationError = null;
    });
    _toast.show(
      context,
      message:
          'تم اعتماد سند التوريد ${posted.code} وإضافة الكميات المقبولة للمخزن.',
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
              'يوجد تعديلات غير محفوظة في سند التوريد. هل تريد الإغلاق بدون حفظ؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('البقاء'),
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
    final settings = ref.watch(purchasingControlSettingsProvider);
    final isBlind = settings.blindReceivingMode;
    final allOrders = ref.watch(purchaseOrdersProvider).orders;
    final grnNotifier = ref.read(goodsReceiptsProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final selectedSup = _selectedSupplier(partners);
    final displayCode = _sequenceNumber > 0
        ? GoodsReceiptNote.formatCode(_sequenceNumber)
        : grnNotifier.peekNextCode();

    final openPoCount = selectedSup == null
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

    final currentModel = _buildModel();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox.expand(
        child: Container(
          color: colors.canvas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Zone 1 — Top Sticky Action Header
              _buildTopHeader(
                context,
                colors: colors,
                displayCode: displayCode,
                selectedSup: selectedSup,
                isBlind: isBlind,
                currentModel: currentModel,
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

              // Zone 2 — Collapsible Door Logistics Header Card
              _buildHeaderCard(
                context,
                colors: colors,
                textTheme: textTheme,
                suppliers: suppliers,
                selectedSup: selectedSup,
                warehouses: activeWarehouses,
              ),

              // Zone 3 — Rapid Entry & PO Pull Toolbar
              if (!_isReadOnly)
                _buildQuickEntryToolbar(
                  context,
                  colors: colors,
                  units: units,
                  openPoCount: openPoCount,
                ),

              // Zone 4 — Expanded Door Inspection Lines Grid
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
                      isBlind: isBlind,
                    ),
                  ),
                ),
              ),

              // Zone 5 — Pinned Full-Width Bottom Summary Footer
              _buildBottomSummaryFooter(
                context,
                colors: colors,
                isBlind: isBlind,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(
    BuildContext context, {
    required WatadColors colors,
    required String displayCode,
    required WatadPartner? selectedSup,
    required bool isBlind,
    required GoodsReceiptNote currentModel,
    required WorkspaceNotifier workspace,
  }) {
    final statusPalette = switch (_status) {
      GoodsReceiptStatus.draft => colors.teal,
      GoodsReceiptStatus.posted => colors.blue,
      GoodsReceiptStatus.partiallyInvoiced => colors.amber,
      GoodsReceiptStatus.invoiced => colors.emerald,
      GoodsReceiptStatus.cancelled => colors.rose,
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
                label: _origin.labelAr,
                palette: colors.teal,
              ),
              AuditTagPill(
                label: _status.labelAr,
                palette: statusPalette,
              ),
              for (var i = 0; i < _linkedPurchaseOrderIds.length; i++)
                InkWell(
                  onTap: () => workspace.openPurchaseOrderEditorTab(
                    orderId: _linkedPurchaseOrderIds[i],
                  ),
                  borderRadius: BorderRadius.circular(5),
                  child: AuditTagPill(
                    label: i < _linkedPurchaseOrderCodes.length
                        ? _linkedPurchaseOrderCodes[i]
                        : 'أمر شراء',
                    palette: colors.blue,
                    icon: Icons.open_in_new_rounded,
                  ),
                ),
              for (var i = 0; i < _linkedInvoiceIds.length; i++)
                InkWell(
                  onTap: () => workspace.openPurchaseInvoiceEditorTab(
                    invoiceId: _linkedInvoiceIds[i],
                  ),
                  borderRadius: BorderRadius.circular(5),
                  child: AuditTagPill(
                    label: i < _linkedInvoiceCodes.length
                        ? _linkedInvoiceCodes[i]
                        : 'فاتورة شراء',
                    palette: colors.indigo,
                    icon: Icons.open_in_new_rounded,
                  ),
                ),
              // Live Blind Mode Toggle Pill
              InkWell(
                onTap: ref
                    .read(purchasingControlSettingsProvider.notifier)
                    .toggleBlindReceivingMode,
                splashFactory: NoSplash.splashFactory,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isBlind ? colors.indigo.tintBg : colors.canvas,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isBlind
                          ? colors.indigo.tintBorder
                          : colors.borderStrong,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isBlind
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 14,
                        color: isBlind
                            ? colors.indigo.primary
                            : colors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isBlind
                            ? 'وضع أمين المخزن مفعّل — الأسعار والتكاليف مخفية'
                            : 'وضع أمين المخزن (إخفاء الأسعار)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isBlind ? FontWeight.w700 : FontWeight.w600,
                          color: isBlind
                              ? colors.indigo.primary
                              : colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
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
              if (_activeGrnId != null && _activeGrnId!.isNotEmpty)
                WatadAuditHistoryButton(
                  module: AuditModule.inventory,
                  entityType: 'goods_receipt',
                  entityId: _activeGrnId!,
                  entityCode: displayCode,
                  entityTitle:
                      'سند توريد $displayCode${selectedSup != null ? " - ${selectedSup.nameAr}" : ""}',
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
                    onPressed: _postGrn,
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('اعتماد الاستلام (Ctrl+Enter)'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.emerald.primary,
                      foregroundColor: Colors.white,
                      splashFactory: NoSplash.splashFactory,
                    ),
                  ),
                ),
              ] else if (currentModel.hasPendingInvoiceQty &&
                  _activeGrnId != null) ...[
                SizedBox(
                  height: 34,
                  child: FilledButton.icon(
                    onPressed: () => workspace.openPurchaseInvoiceEditorTab(
                      sourceGrnId: _activeGrnId,
                      titleOverride: 'فاتورة من $displayCode',
                    ),
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: const Text('تحويل لفاتورة شراء'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.indigo.primary,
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
    final isCancelled = _status == GoodsReceiptStatus.cancelled;
    final palette = isCancelled ? colors.rose : colors.teal;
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
            isCancelled ? Icons.cancel_outlined : Icons.inventory_2_outlined,
            size: 16,
            color: palette.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isCancelled
                  ? 'سند توريد ملغي: ${_cancellationReason ?? ""}'
                  : 'سند توريد معتمد (${_status.labelAr}) • استلم بواسطة ${_postedBy ?? "—"} ($postedStr)',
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

  Widget _buildHeaderCard(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
    required List<WatadPartner> suppliers,
    required WatadPartner? selectedSup,
    required List<WatadWarehouse> warehouses,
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
              if (!_isHeaderExpanded)
                Expanded(
                  child: Text(
                    'المورد: ${selectedSup?.nameAr ?? "غير محدد"}  •  بوليصة: ${_deliveryNoteCtrl.text.trim().isEmpty ? "—" : _deliveryNoteCtrl.text.trim()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  'بيانات الاستلام بالباب',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
              const Spacer(),
              InkWell(
                onTap: () =>
                    setState(() => _isHeaderExpanded = !_isHeaderExpanded),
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
                            ? 'إخفاء بيانات الاستلام'
                            : 'إظهار بيانات الاستلام',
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: WatadSupplierPickerField(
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
                ),
                const SizedBox(width: 12),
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
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: WatadTextField(
                    controller: _deliveryNoteCtrl,
                    focusNode: _deliveryNoteFocus,
                    readOnly: _isReadOnly,
                    label: 'رقم بوليصة المندوب / إذن التسليم',
                    hintText: 'مثل: DN-44901',
                    onChanged: (_) => setState(() => _isDirty = true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: WatadTextField(
                    controller: _driverCtrl,
                    readOnly: _isReadOnly,
                    label: 'بيانات السائق / المندوب',
                    hintText: 'اسم المندوب أو رقم السيارة',
                    onChanged: (_) => setState(() => _isDirty = true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: WatadTextField(
                    controller: _notesCtrl,
                    readOnly: _isReadOnly,
                    label: 'ملحوظة الاستلام',
                    hintText: 'حالة الشحنة أو ملاحظات الفحص',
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
      _isDirty = true;
      _validationError = null;
    });
    _deliveryNoteFocus.requestFocus();
  }

  Widget _buildQuickEntryToolbar(
    BuildContext context, {
    required WatadColors colors,
    required List<WatadUnit> units,
    required int openPoCount,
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
                        color: colors.teal.primary,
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
                    width: 80,
                    child: WatadTextField(
                      controller: _quickQtyCtrl,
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
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    height: 34,
                    child: FilledButton.tonalIcon(
                      onPressed: _openMultiPoPull,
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
                ],
              ),
            ],
          ),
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
                      onPressed: () => _addProductToGrn(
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

  Widget _buildLinesGrid(
    BuildContext context, {
    required WatadColors colors,
    required TextTheme textTheme,
    required List<WatadProduct> allProducts,
    required Map<String, String> unitNames,
    required bool isBlind,
  }) {
    if (_lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 42,
              color: colors.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              'لا توجد أصناف في سند التوريد بعد',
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
        final minWidth = isBlind ? 920.0 : 1140.0;
        final gridWidth =
            constraints.maxWidth > minWidth ? constraints.maxWidth : minWidth;

        return Scrollbar(
          controller: _gridHorizontalCtrl,
          thumbVisibility: constraints.maxWidth < minWidth,
          child: SingleChildScrollView(
            controller: _gridHorizontalCtrl,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: gridWidth,
              child: Column(
                children: [
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: colors.tableHeader,
                      border: Border(bottom: BorderSide(color: colors.border)),
                    ),
                    child: Row(
                      children: [
                        const _GrnGridTh('#', width: 42),
                        const _GrnGridTh('الصنف والكود', flex: 3),
                        const _GrnGridTh('الوحدة', width: 110),
                        const _GrnGridTh('المطلوب', width: 72),
                        const _GrnGridTh('المستلم (مقبول)', width: 96),
                        const _GrnGridTh('بونص', width: 72),
                        const _GrnGridTh('مرفوض بالباب', width: 112),
                        const _GrnGridTh('الصلاحية والتشغيلة', width: 130),
                        if (!isBlind) ...[
                          const _GrnGridTh('التكلفة التقديرية', width: 104),
                          const _GrnGridTh('الإجمالي التقديري', width: 112),
                        ],
                        const _GrnGridTh('إجراء', width: 56),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _gridVerticalCtrl,
                      itemCount: _lines.length,
                      itemBuilder: (context, idx) {
                        final line = _lines[idx];
                        return _buildLineRow(
                          context,
                          idx: idx,
                          line: line,
                          product: productById[line.productId],
                          ctrl: _rowCtrls[line.lineId]!,
                          colors: colors,
                          unitNames: unitNames,
                          isBlind: isBlind,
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
    required GoodsReceiptLine line,
    required WatadProduct? product,
    required _GrnRowControllers ctrl,
    required WatadColors colors,
    required Map<String, String> unitNames,
    required bool isBlind,
  }) {
    final whStock = product == null
        ? 0.0
        : product.warehouseStocks
            .where((w) => w.warehouseId == _warehouseId)
            .fold(0.0, (s, w) => s + w.currentQty);
    final hasShortage = line.shortageAgainstOrder > 0.001;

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
                  Text(
                    line.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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
            width: 110,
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
                              provisionalUnitCost:
                                  line.provisionalUnitCost * ratio,
                            );
                            _lines[idx] = updated;
                            ctrl.syncFromLine(updated);
                            _isDirty = true;
                          });
                        },
                      ),
                    ),
            ),
          ),

          // Ordered Snapshot
          SizedBox(
            width: 72,
            child: Text(
              line.orderedQtySnapshot == null
                  ? '—'
                  : line.orderedQtySnapshot!.toStringAsFixed(0),
              style: TextStyle(
                fontSize: 12,
                fontWeight: hasShortage ? FontWeight.w700 : FontWeight.w500,
                color: hasShortage ? colors.amber.primary : colors.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),

          // Received (Accepted)
          _buildCellInput(
            width: 96,
            controller: ctrl.qtyCtrl,
            focusNode: ctrl.qtyFocus,
            rowIndex: idx,
            colIndex: 1,
            isBlind: isBlind,
            readOnly: _isReadOnly,
            onChanged: (v) {
              final parsed = double.tryParse(v.trim());
              if (parsed == null) return;
              setState(() {
                _lines[idx] =
                    _lines[idx].copyWith(receivedQty: math.max(0, parsed));
                _isDirty = true;
              });
            },
          ),

          // Bonus
          _buildCellInput(
            width: 72,
            controller: ctrl.bonusCtrl,
            focusNode: ctrl.bonusFocus,
            rowIndex: idx,
            colIndex: 2,
            isBlind: isBlind,
            readOnly: _isReadOnly,
            fillColor: line.bonusQty > 0 ? colors.teal.tintBg : null,
            onChanged: (v) {
              final parsed = double.tryParse(v.trim()) ?? 0;
              setState(() {
                _lines[idx] =
                    _lines[idx].copyWith(bonusQty: math.max(0, parsed));
                _isDirty = true;
              });
            },
          ),

          // Rejected at Door + Reason button
          SizedBox(
            width: 112,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Row(
                children: [
                  Expanded(
                    child: _buildCellInput(
                      width: null,
                      controller: ctrl.rejectedCtrl,
                      focusNode: ctrl.rejectedFocus,
                      rowIndex: idx,
                      colIndex: 3,
                      isBlind: isBlind,
                      readOnly: _isReadOnly,
                      fillColor:
                          line.rejectedQty > 0 ? colors.rose.tintBg : null,
                      onChanged: (v) {
                        final parsed = double.tryParse(v.trim()) ?? 0;
                        setState(() {
                          _lines[idx] = _lines[idx].copyWith(
                            rejectedQty: math.max(0, parsed),
                          );
                          _isDirty = true;
                        });
                      },
                    ),
                  ),
                  if (line.rejectedQty > 0 && !_isReadOnly)
                    Tooltip(
                      message: line.rejectionReason ?? 'تحديد سبب الرفض',
                      child: IconButton(
                        onPressed: () async {
                          final reason = await showDialog<String>(
                            context: context,
                            builder: (_) => RejectedItemReasonDialog(
                              productName: line.productName,
                              initialReason: line.rejectionReason,
                            ),
                          );
                          if (reason != null && mounted) {
                            setState(() {
                              _lines[idx] = _lines[idx].copyWith(
                                rejectionReason: reason,
                              );
                              _isDirty = true;
                            });
                          }
                        },
                        icon: Icon(
                          Icons.comment_outlined,
                          size: 15,
                          color: colors.rose.primary,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Expiry & Batch
          SizedBox(
            width: 130,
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
                    color: line.expiryDate != null
                        ? colors.emerald.tintBg
                        : colors.canvas,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: line.expiryDate != null
                          ? colors.emerald.tintBorder
                          : colors.border,
                    ),
                  ),
                  child: Text(
                    line.expiryDate == null
                        ? 'تاريخ الصلاحية'
                        : '${line.expiryDate!.day.toString().padLeft(2, '0')}/${line.expiryDate!.month.toString().padLeft(2, '0')}/${line.expiryDate!.year}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: line.expiryDate != null
                          ? colors.emerald.primary
                          : colors.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Provisional Unit Cost & Line Total (HIDDEN IN BLIND MODE)
          if (!isBlind) ...[
            _buildCellInput(
              width: 104,
              controller: ctrl.costCtrl,
              focusNode: ctrl.costFocus,
              rowIndex: idx,
              colIndex: 4,
              isBlind: isBlind,
              readOnly: _isReadOnly,
              onChanged: (v) {
                final parsed = double.tryParse(v.trim());
                if (parsed == null) return;
                setState(() {
                  _lines[idx] = _lines[idx].copyWith(
                    provisionalUnitCost: math.max(0, parsed),
                  );
                  _isDirty = true;
                });
              },
            ),
            SizedBox(
              width: 112,
              child: Text(
                '${WatadProduct.formatNumber(line.provisionalLineTotal)} ج.م',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],

          // Row Actions
          SizedBox(
            width: 56,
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
    required bool isBlind,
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
            final nodes = _rowCtrls[_lines[rowIndex + 1].lineId]
                ?.cellNodes(isBlind);
            if (nodes != null && colIndex < nodes.length) {
              nodes[colIndex].requestFocus();
            }
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.arrowUp && rowIndex > 0) {
            final nodes = _rowCtrls[_lines[rowIndex - 1].lineId]
                ?.cellNodes(isBlind);
            if (nodes != null && colIndex < nodes.length) {
              nodes[colIndex].requestFocus();
            }
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.delete &&
              HardwareKeyboard.instance.isControlPressed &&
              !readOnly) {
            _pushUndo();
            setState(() {
              final removed = _lines.removeAt(rowIndex);
              _rowCtrls.remove(removed.lineId)?.dispose();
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
            final nodes =
                _rowCtrls[_lines[rowIndex].lineId]?.cellNodes(isBlind) ?? [];
            if (colIndex + 1 < nodes.length) {
              nodes[colIndex + 1].requestFocus();
            } else if (rowIndex + 1 < _lines.length) {
              _rowCtrls[_lines[rowIndex + 1].lineId]
                  ?.cellNodes(isBlind)[1]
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

  Widget _buildBottomSummaryFooter(
    BuildContext context, {
    required WatadColors colors,
    required bool isBlind,
  }) {
    final totalReceived = _lines.fold(0.0, (s, l) => s + l.receivedQty);
    final totalBonus = _lines.fold(0.0, (s, l) => s + l.bonusQty);
    final totalRejected = _lines.fold(0.0, (s, l) => s + l.rejectedQty);
    final provisionalTotal =
        _lines.fold(0.0, (s, l) => s + l.provisionalLineTotal);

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
                    'المستلم: ${totalReceived.toStringAsFixed(totalReceived % 1 == 0 ? 0 : 1)}',
                palette: colors.indigo,
              ),
              if (totalBonus > 0)
                AuditTagPill(
                  label: 'البونص: +${totalBonus.toStringAsFixed(0)}',
                  palette: colors.teal,
                ),
              if (totalRejected > 0)
                Tooltip(
                  message: 'لا يُضاف لرصيد المخزن',
                  child: AuditTagPill(
                    label:
                        'المرفوض بالباب: ${totalRejected.toStringAsFixed(0)}',
                    palette: colors.rose,
                  ),
                ),
            ],
          ),
          if (isBlind)
            AuditTagPill(
              label: 'الأسعار مخفية — استلام مخزني أعمى',
              palette: colors.indigo,
              icon: Icons.visibility_off_outlined,
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colors.teal.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.teal.tintBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'إجمالي القيمة التقديرية (GRNI): ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.teal.primary,
                    ),
                  ),
                  Text(
                    '${WatadProduct.formatNumber(provisionalTotal)} ج.م',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: colors.teal.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GrnGridTh extends StatelessWidget {
  const _GrnGridTh(this.text, {this.width, this.flex});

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
