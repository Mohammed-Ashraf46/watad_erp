import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';
import '../models/purchase_return_models.dart';
import '../providers/purchase_invoices_provider.dart';
import '../providers/purchase_returns_provider.dart';
import '../utils/purchase_order_line_factory.dart';
import '../utils/purchase_return_engine.dart';
import 'widgets/import_purchase_invoice_for_return_dialog.dart';
import 'widgets/product_advanced_search_dialog.dart';
import 'widgets/watad_floating_toast.dart';
import 'widgets/watad_supplier_picker_field.dart';
import 'widgets/watad_unified_discount_field.dart';

/// Full-page Rapid-Entry Purchase Return Editor (`مرتجع مورد`)
/// unified 100% with the 5-zone PurchaseOrder / PurchaseInvoice enterprise shell.
class PurchaseReturnEditorScreen extends ConsumerStatefulWidget {
  const PurchaseReturnEditorScreen({
    super.key,
    this.tabId,
    this.returnId,
    this.sourceInvoiceId,
  });

  final String? tabId;
  final String? returnId;
  final String? sourceInvoiceId;

  @override
  ConsumerState<PurchaseReturnEditorScreen> createState() =>
      _PurchaseReturnEditorScreenState();
}

class _PurchaseReturnEditorScreenState
    extends ConsumerState<PurchaseReturnEditorScreen> {
  static const int _colUom = 0;
  static const int _colQty = 1;
  static const int _colBonus = 2;
  static const int _colCost = 3;
  static const int _colReason = 4;

  final _supplierFocus = FocusNode();
  final _omniboxCtrl = TextEditingController();
  final _omniboxFocus = FocusNode();
  final _quickQtyCtrl = TextEditingController(text: '1');
  final _creditNoteCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _headerDiscountCtrl = TextEditingController(text: '0');
  final _gridScrollCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  late int _sequenceNumber;
  late PurchaseReturnStatus _status;
  String? _supplierId;
  String _supplierCode = '';
  String _supplierName = '';
  late String _warehouseId;
  late String _warehouseName;
  String? _linkedInvoiceId;
  String? _linkedInvoiceCode;
  DateTime _returnDate = DateTime.now();
  PurchaseReturnSettlement _settlementMethod =
      PurchaseReturnSettlement.deductFromBalance;
  PurchaseReturnReason _defaultReason = PurchaseReturnReason.nearExpiry;
  HeaderDiscountType _headerDeductionType = HeaderDiscountType.fixed;
  double _headerDeductionValue = 0;
  String _createdBy = '';
  String? _postedBy;
  DateTime? _postedAt;
  String? _cancellationReason;
  String? _editingId;

  bool _headerCollapsed = false;
  bool _isDirty = false;
  String? _validationError;

  List<PurchaseReturnLine> _lines = [];
  final List<List<PurchaseReturnLine>> _undoStack = [];
  final List<List<PurchaseReturnLine>> _redoStack = [];
  int _lineSeq = 1;

  // Per-row focus nodes & controllers
  final Map<String, List<FocusNode>> _rowFocus = {};
  final Map<String, TextEditingController> _qtyCtrls = {};
  final Map<String, TextEditingController> _bonusCtrls = {};
  final Map<String, TextEditingController> _costCtrls = {};

  ProductFastIndex? _fastIndex;
  List<WatadProduct> _lastIndexedProducts = const [];
  List<WatadProduct> _dropdownSuggestions = [];
  int _highlightedSuggestion = 0;
  String? _quickSelectedUnitId;

  bool get _isReadOnly => _status != PurchaseReturnStatus.draft;
  String get _code => PurchaseReturn.formatCode(_sequenceNumber);

  @override
  void initState() {
    super.initState();
    _initFromState();
  }

  void _initFromState() {
    final partners = ref.read(partnersProvider);
    final suppliers = partners.where((p) => p.isSupplier).toList();
    final warehouses = ref.read(warehousesProvider);

    final defaultSup = suppliers.isNotEmpty ? suppliers.first : null;
    final defaultWh = warehouses.isNotEmpty ? warehouses.first : null;

    _supplierId = defaultSup?.id;
    _supplierCode = defaultSup?.code ?? '';
    _supplierName = defaultSup?.nameAr ?? '';
    _warehouseId = defaultWh?.id ?? 'wh_main';
    _warehouseName = defaultWh?.name ?? 'المخزن الرئيسي';

    if (widget.returnId != null) {
      final existing =
          ref.read(purchaseReturnsProvider.notifier).byId(widget.returnId!);
      if (existing != null) {
        _editingId = existing.id;
        _sequenceNumber = existing.sequenceNumber;
        _status = existing.status;
        _supplierId = existing.supplierId;
        _supplierCode = existing.supplierCodeSnapshot;
        _supplierName = existing.supplierNameSnapshot;
        _warehouseId = existing.warehouseId;
        _warehouseName = existing.warehouseNameSnapshot;
        _linkedInvoiceId = existing.linkedInvoiceId;
        _linkedInvoiceCode = existing.linkedInvoiceCode;
        _returnDate = existing.returnDate;
        _settlementMethod = existing.settlementMethod ==
                PurchaseReturnSettlement.cashRefund
            ? PurchaseReturnSettlement.cashRefund
            : PurchaseReturnSettlement.deductFromBalance;
        _defaultReason = existing.defaultReason;
        _headerDeductionType = existing.headerDeductionType;
        _headerDeductionValue = existing.headerDeductionValue;
        _headerDiscountCtrl.text =
            WatadProduct.formatNumber(existing.headerDeductionValue);
        _creditNoteCtrl.text = existing.supplierCreditNoteNumber ?? '';
        _notesCtrl.text = existing.notes;
        _createdBy = existing.createdBy;
        _postedBy = existing.postedBy;
        _postedAt = existing.postedAt;
        _cancellationReason = existing.cancellationReason;
        _lines = List.of(existing.lines);
        for (final l in _lines) {
          _ensureRowControllers(l);
        }
        return;
      }
    }

    _sequenceNumber =
        ref.read(purchaseReturnsProvider.notifier).peekNextSequence();
    _status = PurchaseReturnStatus.draft;

    if (widget.sourceInvoiceId != null) {
      final inv = ref
          .read(purchaseInvoicesProvider.notifier)
          .byId(widget.sourceInvoiceId!);
      if (inv != null) {
        _applySourceInvoice(inv, pushUndo: false);
      }
    }
  }

  @override
  void dispose() {
    _supplierFocus.dispose();
    _omniboxCtrl.dispose();
    _omniboxFocus.dispose();
    _quickQtyCtrl.dispose();
    _creditNoteCtrl.dispose();
    _notesCtrl.dispose();
    _headerDiscountCtrl.dispose();
    _gridScrollCtrl.dispose();
    _toast.dismiss();
    for (final list in _rowFocus.values) {
      for (final f in list) {
        f.dispose();
      }
    }
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    for (final c in _bonusCtrls.values) {
      c.dispose();
    }
    for (final c in _costCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _ensureRowControllers(PurchaseReturnLine line) {
    _rowFocus.putIfAbsent(
      line.lineId,
      () => List.generate(5, (_) => FocusNode()),
    );
    _qtyCtrls.putIfAbsent(
      line.lineId,
      () => TextEditingController(
        text: WatadProduct.formatNumber(line.returnQty),
      ),
    );
    _bonusCtrls.putIfAbsent(
      line.lineId,
      () => TextEditingController(
        text: WatadProduct.formatNumber(line.returnBonusQty),
      ),
    );
    _costCtrls.putIfAbsent(
      line.lineId,
      () => TextEditingController(
        text: line.unitNetCost.toStringAsFixed(2),
      ),
    );
  }

  void _pushUndo() {
    _undoStack.add(List.of(_lines));
    if (_undoStack.length > 30) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _undo() {
    if (_isReadOnly || _undoStack.isEmpty) return;
    _redoStack.add(List.of(_lines));
    setState(() {
      _lines = _undoStack.removeLast();
      _isDirty = true;
      _syncControllersToLines();
    });
  }

  void _redo() {
    if (_isReadOnly || _redoStack.isEmpty) return;
    _undoStack.add(List.of(_lines));
    setState(() {
      _lines = _redoStack.removeLast();
      _isDirty = true;
      _syncControllersToLines();
    });
  }

  void _syncControllersToLines() {
    for (final l in _lines) {
      _ensureRowControllers(l);
      _qtyCtrls[l.lineId]!.text = WatadProduct.formatNumber(l.returnQty);
      _bonusCtrls[l.lineId]!.text =
          WatadProduct.formatNumber(l.returnBonusQty);
      _costCtrls[l.lineId]!.text = l.unitNetCost.toStringAsFixed(2);
    }
  }

  void _applySourceInvoice(PurchaseInvoice inv, {bool pushUndo = true}) {
    final generated = PurchaseReturnEngine.buildDraftLinesFromInvoice(
      inv,
      defaultReason: _defaultReason,
    );
    if (generated.isEmpty) {
      _toast.show(
        context,
        message: 'لا توجد كميات متبقية قابلة للإرجاع في الفاتورة ${inv.code}',
        tone: WatadToastTone.warning,
      );
      return;
    }
    if (pushUndo) _pushUndo();
    setState(() {
      _supplierId = inv.supplierId;
      _supplierCode = inv.supplierCodeSnapshot;
      _supplierName = inv.supplierNameSnapshot;
      _warehouseId = inv.warehouseId;
      _warehouseName = inv.warehouseNameSnapshot;
      _linkedInvoiceId = inv.id;
      _linkedInvoiceCode = inv.code;
      _lines = generated;
      _isDirty = pushUndo;
      _validationError = null;
      for (final l in _lines) {
        _ensureRowControllers(l);
      }
    });
  }

  String _resolveUnitName(String unitId) {
    final units = ref.read(unitsProvider);
    for (final u in units) {
      if (u.id == unitId) return u.nameAr;
    }
    return unitId;
  }

  void _addProductLine(
    WatadProduct product, {
    ProductUnitConfig? matchedUnit,
  }) {
    if (_isReadOnly) return;
    _pushUndo();
    final qtyToAdd = math.max(
      1.0,
      double.tryParse(_quickQtyCtrl.text.trim()) ?? 1.0,
    );
    final existingIdx = _lines.indexWhere((l) => l.productId == product.id);
    if (existingIdx >= 0) {
      final curr = _lines[existingIdx];
      final nextQty = curr.returnQty + qtyToAdd;
      final updated = curr.copyWith(returnQty: nextQty);
      setState(() {
        _lines[existingIdx] = updated;
        _qtyCtrls[curr.lineId]?.text = WatadProduct.formatNumber(nextQty);
        _dropdownSuggestions = [];
        _omniboxCtrl.clear();
        _quickQtyCtrl.text = '1';
        _isDirty = true;
        _validationError = null;
      });
      _rowFocus[curr.lineId]?[_colQty].requestFocus();
      return;
    }

    ProductUnitConfig unit = matchedUnit ?? product.baseUnit;
    if (_quickSelectedUnitId != null && matchedUnit == null) {
      for (final u in product.units) {
        if (u.unitId == _quickSelectedUnitId) {
          unit = u;
          break;
        }
      }
    }

    final baseCost =
        product.lastNetCost > 0 ? product.lastNetCost : product.averageCost;
    final cost = baseCost * unit.conversionFactor;
    final primaryBarcode =
        unit.barcodes.isNotEmpty ? unit.barcodes.first.barcode : null;
    final newLine = PurchaseReturnLine(
      lineId: 'prl_${DateTime.now().microsecondsSinceEpoch}_${_lineSeq++}',
      productId: product.id,
      productCode: product.itemCode,
      productName: product.nameAr,
      primaryBarcode: primaryBarcode,
      unitId: unit.unitId,
      unitName: _resolveUnitName(unit.unitId),
      conversionFactor: unit.conversionFactor,
      returnQty: qtyToAdd,
      unitNetCost: cost,
      reason: _defaultReason,
    );
    _ensureRowControllers(newLine);
    setState(() {
      _lines = [..._lines, newLine];
      _dropdownSuggestions = [];
      _omniboxCtrl.clear();
      _quickQtyCtrl.text = '1';
      _quickSelectedUnitId = null;
      _isDirty = true;
      _validationError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _rowFocus[newLine.lineId]?[_colQty].requestFocus();
      }
    });
  }

  void _onOmniboxChanged(String raw, List<WatadProduct> products) {
    if (!identical(_lastIndexedProducts, products)) {
      _fastIndex = ProductFastIndex.fromProducts(products);
      _lastIndexedProducts = products;
    }
    final q = raw.trim();
    if (q.isEmpty) {
      setState(() => _dropdownSuggestions = []);
      return;
    }
    final exact = _fastIndex!.lookupExact(q);
    if (exact != null && q.length >= 6) {
      _addProductLine(exact.product, matchedUnit: exact.matchedUnit);
      return;
    }
    setState(() {
      _dropdownSuggestions = _fastIndex!.searchByName(q, limit: 8);
      _highlightedSuggestion = 0;
    });
  }

  void _submitOmnibox(List<WatadProduct> products) {
    if (_isReadOnly) return;
    if (!identical(_lastIndexedProducts, products)) {
      _fastIndex = ProductFastIndex.fromProducts(products);
      _lastIndexedProducts = products;
    }
    final q = _omniboxCtrl.text.trim();
    if (q.isEmpty) return;
    final exact = _fastIndex!.lookupExact(q);
    if (exact != null) {
      _addProductLine(exact.product, matchedUnit: exact.matchedUnit);
      return;
    }
    if (_dropdownSuggestions.isNotEmpty) {
      final idx =
          _highlightedSuggestion.clamp(0, _dropdownSuggestions.length - 1);
      _addProductLine(_dropdownSuggestions[idx]);
      return;
    }
    _toast.show(
      context,
      message: 'لم يتم العثور على صنف مطابق للكود أو الباركود "$q".',
      tone: WatadToastTone.warning,
    );
  }

  Future<void> _openAdvancedSearch() async {
    if (_isReadOnly) return;
    final picked = await showDialog<WatadProduct>(
      context: context,
      builder: (_) => ProductAdvancedSearchDialog(
        supplierName: _supplierName.isEmpty ? null : _supplierName,
        warehouseId: _warehouseId,
      ),
    );
    if (picked != null && mounted) {
      _addProductLine(picked);
    }
  }

  Future<void> _openImportInvoiceDialog() async {
    if (_isReadOnly) return;
    final inv = await ImportPurchaseInvoiceForReturnDialog.show(
      context,
      initialSupplierId: (_supplierId == null || _supplierId!.isEmpty)
          ? null
          : _supplierId,
    );
    if (inv != null && mounted) {
      _applySourceInvoice(inv);
    }
  }

  PurchaseReturn _buildDraftModel() {
    return PurchaseReturn(
      id: _editingId ?? '',
      sequenceNumber: _sequenceNumber,
      status: _status,
      supplierId: _supplierId ?? '',
      supplierCodeSnapshot: _supplierCode,
      supplierNameSnapshot: _supplierName,
      warehouseId: _warehouseId,
      warehouseNameSnapshot: _warehouseName,
      linkedInvoiceId: _linkedInvoiceId,
      linkedInvoiceCode: _linkedInvoiceCode,
      supplierCreditNoteNumber: _creditNoteCtrl.text.trim().isEmpty
          ? null
          : _creditNoteCtrl.text.trim(),
      returnDate: _returnDate,
      settlementMethod: _settlementMethod,
      defaultReason: _defaultReason,
      headerDeductionType: _headerDeductionType,
      headerDeductionValue: _headerDeductionValue,
      createdBy: _createdBy,
      postedBy: _postedBy,
      postedAt: _postedAt,
      cancellationReason: _cancellationReason,
      notes: _notesCtrl.text.trim(),
      lines: _lines,
    );
  }

  void _saveDraft() {
    if (_isReadOnly) return;
    if (_supplierId == null || _supplierId!.isEmpty) {
      setState(() => _validationError = 'يرجى اختيار المورد أولاً.');
      _supplierFocus.requestFocus();
      return;
    }
    final saved =
        ref.read(purchaseReturnsProvider.notifier).saveDraft(_buildDraftModel());
    setState(() {
      _editingId = saved.id;
      _sequenceNumber = saved.sequenceNumber;
      _createdBy = saved.createdBy;
      _isDirty = false;
      _validationError = null;
    });
    _toast.show(
      context,
      message: 'تم حفظ مسودة المرتجع ${saved.code}',
      tone: WatadToastTone.success,
    );
  }

  void _postReturn() {
    if (_isReadOnly) return;
    final result =
        ref.read(purchaseReturnsProvider.notifier).postReturn(_buildDraftModel());
    if (result.error != null) {
      setState(() => _validationError = result.error);
      _toast.show(
        context,
        message: result.error!,
        tone: WatadToastTone.error,
      );
      return;
    }
    final posted = result.posted!;
    setState(() {
      _editingId = posted.id;
      _sequenceNumber = posted.sequenceNumber;
      _status = posted.status;
      _postedBy = posted.postedBy;
      _postedAt = posted.postedAt;
      _isDirty = false;
      _validationError = null;
    });
    _toast.show(
      context,
      message:
          'تم اعتماد المرتجع ${posted.code} وخصم المخزون وتخفيض حساب المورد',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _handleClose() async {
    if (_isDirty && !_isReadOnly) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تعديلات غير محفوظة'),
            content: const Text(
              'يوجد تعديلات غير محفوظة على مرتجع المورد. هل تريد الإغلاق بدون حفظ؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('البقاء في المحرر'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('إغلاق بدون حفظ'),
              ),
            ],
          ),
        ),
      );
      if (confirm != true || !mounted) return;
    }
    if (widget.tabId != null) {
      ref.read(workspaceProvider.notifier).closeTab(widget.tabId!);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _moveFocus(int rowIdx, int colIdx) {
    if (rowIdx < 0 || rowIdx >= _lines.length) return;
    final lineId = _lines[rowIdx].lineId;
    _rowFocus[lineId]?[colIdx].requestFocus();
  }

  double _warehouseStockOf(WatadProduct p) => p.warehouseStocks
      .where((w) => w.warehouseId == _warehouseId)
      .fold(0.0, (sum, w) => sum + w.currentQty);

  double get _subtotal => _lines.fold(0.0, (s, l) => s + l.lineNetTotal);
  double get _discountAmount =>
      _headerDeductionType == HeaderDiscountType.percent
          ? (_subtotal * _headerDeductionValue / 100.0).clamp(0.0, _subtotal)
          : _headerDeductionValue.clamp(0.0, _subtotal);
  double get _netTotal =>
      (_subtotal - _discountAmount).clamp(0.0, double.infinity);

  double get _totalReturnUnits =>
      _lines.fold(0.0, (s, l) => s + l.returnQty);
  double get _totalBonusUnits =>
      _lines.fold(0.0, (s, l) => s + l.returnBonusQty);

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final workspace = ref.read(workspaceProvider.notifier);
    final partners = ref.watch(partnersProvider);
    final suppliers = partners.where((p) => p.isSupplier).toList();
    final warehouses = ref.watch(warehousesProvider);
    final units = ref.watch(unitsProvider);
    final products = ref.watch(productsProvider).products;

    WatadPartner? selectedSupplier;
    if (_supplierId != null) {
      for (final s in suppliers) {
        if (s.id == _supplierId) {
          selectedSupplier = s;
          break;
        }
      }
    }

    final statusPalette = switch (_status) {
      PurchaseReturnStatus.draft => colors.teal,
      PurchaseReturnStatus.posted => colors.emerald,
      PurchaseReturnStatus.cancelled => colors.rose,
    };

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.f1): () =>
              _supplierFocus.requestFocus(),
          const SingleActivator(LogicalKeyboardKey.f2): () =>
              _omniboxFocus.requestFocus(),
          const SingleActivator(LogicalKeyboardKey.f3): _openAdvancedSearch,
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
          const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redo,
          const SingleActivator(LogicalKeyboardKey.keyS, control: true):
              _saveDraft,
          const SingleActivator(LogicalKeyboardKey.enter, control: true):
              _postReturn,
        },
        child: Scaffold(
          backgroundColor: colors.canvas,
          body: SizedBox.expand(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Zone 1 — Top Sticky Action Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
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
                            label: _code,
                            palette: colors.indigo,
                            fontSize: 12.5,
                          ),
                          AuditTagPill(
                            label: _status.labelAr,
                            palette: statusPalette,
                          ),
                          if (_linkedInvoiceCode != null)
                            InkWell(
                              onTap: _linkedInvoiceId == null
                                  ? null
                                  : () => workspace.openPurchaseInvoiceEditorTab(
                                        invoiceId: _linkedInvoiceId,
                                        titleOverride:
                                            'فاتورة $_linkedInvoiceCode',
                                      ),
                              splashFactory: NoSplash.splashFactory,
                              borderRadius: BorderRadius.circular(5),
                              child: AuditTagPill(
                                label: 'مرتبط بفاتورة $_linkedInvoiceCode',
                                palette: colors.blue,
                                icon: Icons.open_in_new_rounded,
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
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            IconButton(
                              onPressed: _redoStack.isEmpty ? null : _redo,
                              tooltip: 'إعادة (Ctrl+Y)',
                              icon: const Icon(Icons.redo_rounded, size: 18),
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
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
                          if (_editingId != null)
                            WatadAuditHistoryButton(
                              module: AuditModule.purchasing,
                              entityType: 'purchase_return',
                              entityId: _editingId!,
                              entityCode: _code,
                              entityTitle: 'مرتجع مورد $_code',
                            ),
                          SizedBox(
                            height: 34,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                final txt = PurchaseReturnShareFormatter
                                    .formatForWhatsApp(
                                  _buildDraftModel(),
                                  includePrices: true,
                                );
                                Clipboard.setData(ClipboardData(text: txt));
                                _toast.show(
                                  context,
                                  message: 'تم نسخ ملخص المرتجع للواتساب',
                                  tone: WatadToastTone.success,
                                );
                              },
                              icon: const Icon(Icons.share_outlined, size: 15),
                              label: const Text('نسخ للواتساب'),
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
                                onPressed: _postReturn,
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                ),
                                label: const Text(
                                  'اعتماد المرتجع (Ctrl+Enter)',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.emerald.primary,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
                          SizedBox(
                            height: 34,
                            child: OutlinedButton(
                              onPressed: _handleClose,
                              child: const Text('إغلاق'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Inline Validation Banner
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
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.rose.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              setState(() => _validationError = null),
                          icon: const Icon(Icons.close, size: 15),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 24,
                            minHeight: 24,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Zone 2 — Collapsible Header Metadata Card (strictly WatadLabeledField)
                Container(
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
                          InkWell(
                            onTap: () => setState(
                              () => _headerCollapsed = !_headerCollapsed,
                            ),
                            borderRadius: BorderRadius.circular(4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _headerCollapsed
                                      ? Icons.keyboard_arrow_down
                                      : Icons.keyboard_arrow_up,
                                  size: 18,
                                  color: colors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _headerCollapsed
                                      ? 'إظهار بيانات المرتجع'
                                      : 'إخفاء بيانات المرتجع',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_headerCollapsed) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'المورد: ${_supplierName.isEmpty ? "غير محدد" : _supplierName}  •  المخزن: $_warehouseName  •  التسوية: ${_settlementMethod == PurchaseReturnSettlement.cashRefund ? "استرداد نقدي" : "خصم من حساب المورد"}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (!_headerCollapsed) ...[
                        const SizedBox(height: 10),
                        // Row 1
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  WatadSupplierPickerField(
                                    selectedSupplierId: _supplierId,
                                    initialDisplayText: _supplierName,
                                    focusNode: _supplierFocus,
                                    readOnly: _isReadOnly,
                                    onSupplierSelected: (sup) {
                                      setState(() {
                                        _supplierId = sup.id;
                                        _supplierCode = sup.code;
                                        _supplierName = sup.nameAr;
                                        _isDirty = true;
                                        _validationError = null;
                                      });
                                      _omniboxFocus.requestFocus();
                                    },
                                    onCleared: () {
                                      setState(() {
                                        _supplierId = null;
                                        _supplierCode = '';
                                        _supplierName = '';
                                        _isDirty = true;
                                      });
                                    },
                                  ),
                                  if (selectedSupplier != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        'رصيد المورد: ${WatadProduct.formatNumber(selectedSupplier.payableBalance)} ج.م · مشتريات الشهر: ${WatadProduct.formatNumber(selectedSupplier.performance.monthlyPurchases)} ج.م',
                                        style: TextStyle(
                                          fontSize: 11,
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
                            Expanded(
                              flex: 2,
                              child: WatadDropdownField<String?>(
                                label: 'المخزن المسحوب منه',
                                isRequired: true,
                                value: warehouses
                                        .any((w) => w.id == _warehouseId)
                                    ? _warehouseId
                                    : null,
                                items: [
                                  for (final w in warehouses)
                                    DropdownMenuItem<String?>(
                                      value: w.id,
                                      child: Text(
                                        w.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: _isReadOnly
                                    ? null
                                    : (id) {
                                        if (id == null) return;
                                        final wh = warehouses.firstWhere(
                                          (w) => w.id == id,
                                        );
                                        setState(() {
                                          _warehouseId = wh.id;
                                          _warehouseName = wh.name;
                                          _isDirty = true;
                                        });
                                      },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 2,
                              child: WatadLabeledField(
                                label: 'تاريخ المرتجع',
                                isRequired: true,
                                child: InkWell(
                                  onTap: _isReadOnly
                                      ? null
                                      : () async {
                                          final picked = await showDatePicker(
                                            context: context,
                                            initialDate: _returnDate,
                                            firstDate: DateTime(2020),
                                            lastDate: DateTime(2035),
                                          );
                                          if (picked != null) {
                                            setState(() {
                                              _returnDate = picked;
                                              _isDirty = true;
                                            });
                                          }
                                        },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    height: 40,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _isReadOnly
                                          ? colors.panel
                                          : colors.surface,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.calendar_today_outlined,
                                          size: 15,
                                          color: colors.textSecondary,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _fmtDate(_returnDate),
                                          style: textTheme.bodySmall?.copyWith(
                                            color: colors.textPrimary,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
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
                              child: WatadDropdownField<PurchaseReturnSettlement>(
                                label: 'طريقة التسوية',
                                value: _settlementMethod,
                                items: const [
                                  DropdownMenuItem(
                                    value: PurchaseReturnSettlement
                                        .deductFromBalance,
                                    child: Text('خصم من حساب المورد'),
                                  ),
                                  DropdownMenuItem(
                                    value: PurchaseReturnSettlement.cashRefund,
                                    child: Text('استرداد نقدي'),
                                  ),
                                ],
                                onChanged: _isReadOnly
                                    ? null
                                    : (v) {
                                        if (v != null) {
                                          setState(() {
                                            _settlementMethod = v;
                                            _isDirty = true;
                                          });
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 2,
                              child: WatadDropdownField<PurchaseReturnReason>(
                                label: 'السبب العام',
                                value: _defaultReason,
                                items: [
                                  for (final r in PurchaseReturnReason.values)
                                    DropdownMenuItem(
                                      value: r,
                                      child: Text(r.labelAr),
                                    ),
                                ],
                                onChanged: _isReadOnly
                                    ? null
                                    : (v) {
                                        if (v != null) {
                                          setState(() {
                                            _defaultReason = v;
                                            _isDirty = true;
                                          });
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 2,
                              child: WatadTextField(
                                controller: _creditNoteCtrl,
                                readOnly: _isReadOnly,
                                label: 'رقم إشعار المورد (اختياري)',
                                hintText: 'مثال: CN-408',
                                onChanged: (_) =>
                                    setState(() => _isDirty = true),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 3,
                              child: WatadTextField(
                                controller: _notesCtrl,
                                readOnly: _isReadOnly,
                                label: 'ملحوظة',
                                hintText: 'ملاحظات تسليم المرتجع أو الاستبدال...',
                                onChanged: (_) =>
                                    setState(() => _isDirty = true),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Zone 3 — Unified Rapid Entry Toolbar (F2 Direct Entry, F3 Advanced Search, Import PI)
                if (!_isReadOnly)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(bottom: BorderSide(color: colors.border)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: WatadTextField(
                                controller: _omniboxCtrl,
                                focusNode: _omniboxFocus,
                                hintText:
                                    'F2: امسح باركود أو اكتب كود/اسم الصنف لإضافته للمرتجع...',
                                prefixIcon: const Icon(
                                  Icons.qr_code_scanner_outlined,
                                  size: 18,
                                ),
                                suffixIcon: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 8,
                                  ),
                                  child: _KeycapBadge('F2'),
                                ),
                                onChanged: (v) =>
                                    _onOmniboxChanged(v, products),
                                onSubmitted: (_) => _submitOmnibox(products),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 78,
                              child: WatadTextField(
                                controller: _quickQtyCtrl,
                                hintText: 'الكمية',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onSubmitted: (_) => _submitOmnibox(products),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 120,
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: colors.border),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String?>(
                                    value: units.any(
                                      (u) => u.id == _quickSelectedUnitId,
                                    )
                                        ? _quickSelectedUnitId
                                        : null,
                                    isExpanded: true,
                                    dropdownColor: colors.panel,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.textPrimary,
                                    ),
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('الوحدة الافتراضية'),
                                      ),
                                      for (final u in units)
                                        DropdownMenuItem<String?>(
                                          value: u.id,
                                          child: Text(
                                            u.nameAr,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: (v) => setState(
                                      () => _quickSelectedUnitId = v,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 40,
                              child: FilledButton.icon(
                                onPressed: () => _submitOmnibox(products),
                                icon: const Icon(Icons.add, size: 16),
                                label: const Text('إضافة'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 40,
                              child: OutlinedButton.icon(
                                onPressed: _openAdvancedSearch,
                                icon: const Icon(Icons.search, size: 16),
                                label: const Text('بحث متقدم (F3)'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 40,
                              child: OutlinedButton.icon(
                                onPressed: _openImportInvoiceDialog,
                                icon: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 16,
                                ),
                                label: const Text('استيراد من فاتورة شراء'),
                              ),
                            ),
                          ],
                        ),
                        if (_dropdownSuggestions.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            constraints: const BoxConstraints(maxHeight: 210),
                            decoration: BoxDecoration(
                              color: colors.panel,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.borderStrong),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: _dropdownSuggestions.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: colors.border),
                              itemBuilder: (ctx, i) {
                                final p = _dropdownSuggestions[i];
                                final stock = _warehouseStockOf(p);
                                return InkWell(
                                  onTap: () => _addProductLine(p),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          p.itemCode,
                                          style: textTheme.labelMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: colors.blue.primary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            p.nameAr,
                                            style: textTheme.bodySmall?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          'متاح: ${WatadProduct.formatNumber(stock)} • آخر تكلفة: ${WatadProduct.formatNumber(p.lastNetCost)} ج.م',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),

                // Zone 4 — Expanded Lines Grid
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: colors.canvas,
                    child: _lines.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.assignment_return_outlined,
                                  size: 44,
                                  color: colors.textMuted,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'أضف أصنافاً بالباركود (F2) أو البحث المتقدم (F3) أو استورد من فاتورة شراء',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              const minW = 820.0;
                              final tableW = math.max(
                                constraints.maxWidth,
                                minW,
                              );
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: tableW,
                                  height: constraints.maxHeight,
                                  child: Column(
                                    children: [
                                      // Grid Header
                                      Container(
                                        height: 38,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.tableHeader,
                                          border: Border(
                                            bottom: BorderSide(
                                              color: colors.borderStrong,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const SizedBox(
                                              width: 36,
                                              child: Text('#'),
                                            ),
                                            const Expanded(
                                              flex: 3,
                                              child: Text('الصنف'),
                                            ),
                                            const SizedBox(
                                              width: 130,
                                              child: Text('الوحدة'),
                                            ),
                                            const SizedBox(
                                              width: 95,
                                              child: Text('الكمية المرتجعة'),
                                            ),
                                            const SizedBox(
                                              width: 85,
                                              child: Text('بونص مرتجع'),
                                            ),
                                            const SizedBox(
                                              width: 105,
                                              child: Text('سعر الوحدة'),
                                            ),
                                            const SizedBox(
                                              width: 135,
                                              child: Text('سبب السطر'),
                                            ),
                                            const SizedBox(
                                              width: 105,
                                              child: Text(
                                                'الإجمالي',
                                                textAlign: TextAlign.end,
                                              ),
                                            ),
                                            if (!_isReadOnly)
                                              const SizedBox(width: 40),
                                          ],
                                        ),
                                      ),
                              // Rows
                              Expanded(
                                child: RepaintBoundary(
                                  child: ListView.separated(
                                    controller: _gridScrollCtrl,
                                    itemCount: _lines.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      color: colors.border,
                                    ),
                                    itemBuilder: (context, idx) {
                                      final line = _lines[idx];
                                      _ensureRowControllers(line);
                                      WatadProduct? product;
                                      for (final p in products) {
                                        if (p.id == line.productId) {
                                          product = p;
                                          break;
                                        }
                                      }
                                      final prodUnits =
                                          product?.units ?? const [];
                                      final whStock = product != null
                                          ? _warehouseStockOf(product)
                                          : null;
                                      final nodes = _rowFocus[line.lineId]!;

                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 6,
                                        ),
                                        color: idx.isOdd
                                            ? colors.tableRowAlt
                                            : colors.surface,
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 36,
                                              child: Text(
                                                '${idx + 1}',
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: colors.textMuted,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 3,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    line.productName,
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: colors.textPrimary,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  Text(
                                                    '${line.productCode}'
                                                    '${whStock != null ? " • متاح بالمخزن: ${WatadProduct.formatNumber(whStock)}" : ""}'
                                                    '${line.maxReturnableQtySnapshot != null ? " • حد الفاتورة: ${WatadProduct.formatNumber(line.maxReturnableQtySnapshot!)}" : ""}',
                                                    style: textTheme.labelSmall
                                                        ?.copyWith(
                                                      color:
                                                          colors.textSecondary,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            SizedBox(
                                              width: 130,
                                              child: prodUnits.isEmpty
                                                  ? Text(
                                                      line.unitName,
                                                      style:
                                                          textTheme.bodySmall,
                                                    )
                                                  : DropdownButton<String>(
                                                      focusNode: nodes[_colUom],
                                                      value: prodUnits.any(
                                                        (u) =>
                                                            u.unitId ==
                                                            line.unitId,
                                                      )
                                                          ? line.unitId
                                                          : prodUnits
                                                              .first.unitId,
                                                      dropdownColor:
                                                          colors.panel,
                                                      isExpanded: true,
                                                      isDense: true,
                                                      underline:
                                                          const SizedBox
                                                              .shrink(),
                                                      items: prodUnits
                                                          .map(
                                                            (u) =>
                                                                DropdownMenuItem(
                                                              value: u.unitId,
                                                              child: Text(
                                                                _resolveUnitName(
                                                                  u.unitId,
                                                                ),
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                          )
                                                          .toList(),
                                                      onChanged: _isReadOnly
                                                          ? null
                                                          : (uId) {
                                                              if (uId == null) {
                                                                return;
                                                              }
                                                              final u =
                                                                  prodUnits
                                                                      .firstWhere(
                                                                (x) =>
                                                                    x.unitId ==
                                                                    uId,
                                                              );
                                                              _pushUndo();
                                                              final baseCost = product!
                                                                          .lastNetCost >
                                                                      0
                                                                  ? product
                                                                      .lastNetCost
                                                                  : product
                                                                      .averageCost;
                                                              final newCost =
                                                                  baseCost *
                                                                      u.conversionFactor;
                                                              final uName =
                                                                  _resolveUnitName(
                                                                u.unitId,
                                                              );
                                                              setState(() {
                                                                _lines[idx] =
                                                                    line.copyWith(
                                                                  unitId:
                                                                      u.unitId,
                                                                  unitName:
                                                                      uName,
                                                                  conversionFactor:
                                                                      u.conversionFactor,
                                                                  unitNetCost:
                                                                      newCost,
                                                                );
                                                                _costCtrls[line
                                                                            .lineId]
                                                                        ?.text =
                                                                    newCost
                                                                        .toStringAsFixed(
                                                                  2,
                                                                );
                                                                _isDirty = true;
                                                              });
                                                            },
                                                    ),
                                            ),
                                            const SizedBox(width: 6),
                                            SizedBox(
                                              width: 89,
                                              child: _GridCellField(
                                                controller:
                                                    _qtyCtrls[line.lineId]!,
                                                focusNode: nodes[_colQty],
                                                readOnly: _isReadOnly,
                                                onChanged: (v) {
                                                  final parsed =
                                                      double.tryParse(v) ?? 0;
                                                  setState(() {
                                                    _lines[idx] = line.copyWith(
                                                      returnQty: parsed,
                                                    );
                                                    _isDirty = true;
                                                  });
                                                },
                                                onSubmitted: (_) =>
                                                    _moveFocus(idx, _colBonus),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            SizedBox(
                                              width: 79,
                                              child: _GridCellField(
                                                controller:
                                                    _bonusCtrls[line.lineId]!,
                                                focusNode: nodes[_colBonus],
                                                readOnly: _isReadOnly,
                                                onChanged: (v) {
                                                  final parsed =
                                                      double.tryParse(v) ?? 0;
                                                  setState(() {
                                                    _lines[idx] = line.copyWith(
                                                      returnBonusQty: parsed,
                                                    );
                                                    _isDirty = true;
                                                  });
                                                },
                                                onSubmitted: (_) =>
                                                    _moveFocus(idx, _colCost),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            SizedBox(
                                              width: 99,
                                              child: _GridCellField(
                                                controller:
                                                    _costCtrls[line.lineId]!,
                                                focusNode: nodes[_colCost],
                                                readOnly: _isReadOnly,
                                                onChanged: (v) {
                                                  final parsed =
                                                      double.tryParse(v) ?? 0;
                                                  setState(() {
                                                    _lines[idx] = line.copyWith(
                                                      unitNetCost: parsed,
                                                    );
                                                    _isDirty = true;
                                                  });
                                                },
                                                onSubmitted: (_) {
                                                  if (idx + 1 < _lines.length) {
                                                    _moveFocus(
                                                      idx + 1,
                                                      _colQty,
                                                    );
                                                  } else {
                                                    _omniboxFocus
                                                        .requestFocus();
                                                  }
                                                },
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            SizedBox(
                                              width: 129,
                                              child: DropdownButton<
                                                  PurchaseReturnReason>(
                                                focusNode: nodes[_colReason],
                                                value: line.reason,
                                                dropdownColor: colors.panel,
                                                isExpanded: true,
                                                isDense: true,
                                                underline:
                                                    const SizedBox.shrink(),
                                                items: PurchaseReturnReason
                                                    .values
                                                    .map(
                                                      (r) => DropdownMenuItem(
                                                        value: r,
                                                        child: Text(
                                                          r.labelAr,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                                onChanged: _isReadOnly
                                                    ? null
                                                    : (r) {
                                                        if (r == null) return;
                                                        setState(() {
                                                          _lines[idx] =
                                                              line.copyWith(
                                                            reason: r,
                                                          );
                                                          _isDirty = true;
                                                        });
                                                      },
                                              ),
                                            ),
                                            SizedBox(
                                              width: 105,
                                              child: Text(
                                                '${WatadProduct.formatNumber(line.lineNetTotal)} ج.م',
                                                textAlign: TextAlign.end,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            if (!_isReadOnly)
                                              SizedBox(
                                                width: 40,
                                                child: IconButton(
                                                  icon: Icon(
                                                    Icons.delete_outline,
                                                    size: 17,
                                                    color: colors.rose.primary,
                                                  ),
                                                  onPressed: () {
                                                    _pushUndo();
                                                    setState(() {
                                                      _lines.removeAt(idx);
                                                      _isDirty = true;
                                                    });
                                                  },
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    },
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

                // Zone 5 — Pinned Full-Width Bottom Financial Summary Footer (NO Save/Approve buttons here)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final showHints = constraints.maxWidth >= 1360;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(
                          top: BorderSide(color: colors.borderStrong, width: 1),
                        ),
                      ),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Start counters & shortcut hints
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _FooterStatPill(
                                label: 'الأصناف',
                                value: '${_lines.length}',
                              ),
                              _FooterStatPill(
                                label: 'المرتجع',
                                value: WatadProduct.formatNumber(
                                  _totalReturnUnits,
                                  decimals: 0,
                                ),
                              ),
                              _FooterStatPill(
                                label: 'البونص',
                                value: WatadProduct.formatNumber(
                                  _totalBonusUnits,
                                  decimals: 0,
                                ),
                              ),
                              if (showHints)
                                Text(
                                  'F1 المورد • F2 الصنف • F3 بحث متقدم • Ctrl+Enter اعتماد',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.textMuted,
                                  ),
                                ),
                            ],
                          ),

                          // End financial totals + discount
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'خصم / تسوية:',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  WatadUnifiedDiscountField(
                                    controller: _headerDiscountCtrl,
                                    discountType: _headerDeductionType,
                                    readOnly: _isReadOnly,
                                    onTypeChanged: (t) => setState(() {
                                      _headerDeductionType = t;
                                      _isDirty = true;
                                    }),
                                    onValueChanged: (v) => setState(() {
                                      _headerDeductionValue =
                                          double.tryParse(v) ?? 0;
                                      _isDirty = true;
                                    }),
                                  ),
                                ],
                              ),
                              _FooterStatPill(
                                label: 'قبل الخصم',
                                value:
                                    '${WatadProduct.formatNumber(_subtotal)} ج.م',
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.emerald.tintBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: colors.emerald.tintBorder,
                                  ),
                                ),
                                child: Text(
                                  'صافي المرتجع: ${WatadProduct.formatNumber(_netTotal)} ج.م',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: colors.emerald.primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KeycapBadge extends StatelessWidget {
  const _KeycapBadge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
      ),
    );
  }
}

class _FooterStatPill extends StatelessWidget {
  const _FooterStatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: TextStyle(fontSize: 11, color: colors.textSecondary),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _GridCellField extends StatelessWidget {
  const _GridCellField({
    required this.controller,
    required this.focusNode,
    required this.readOnly,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool readOnly;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return SizedBox(
      height: 32,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        readOnly: readOnly,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
        decoration: InputDecoration(
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          filled: true,
          fillColor: readOnly ? colors.panel : colors.canvas,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: BorderSide(color: colors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: BorderSide(color: colors.border),
          ),
        ),
      ),
    );
  }
}
