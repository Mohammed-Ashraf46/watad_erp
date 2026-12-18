import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';
import '../engine/inventory_ops_engine.dart';
import '../models/inventory_ops_models.dart';
import '../providers/inventory_ops_providers.dart';

/// Rapid-entry 4-zone editor for Inter-Warehouse Stock Transfers (`TRN...`).
class WarehouseTransferEditorScreen extends ConsumerStatefulWidget {
  const WarehouseTransferEditorScreen({
    super.key,
    this.tabId,
    this.transferId,
  });

  final String? tabId;
  final String? transferId;

  @override
  ConsumerState<WarehouseTransferEditorScreen> createState() =>
      _WarehouseTransferEditorScreenState();
}

class _WarehouseTransferEditorScreenState
    extends ConsumerState<WarehouseTransferEditorScreen> {
  static const int _maxUndoDepth = 30;
  static const Object _omniboxTapGroup = Object();

  String? _docId;
  late String _docCode;
  late DateTime _transferDate;
  late String _sourceWhId;
  late String _destWhId;
  WarehouseTransferStatus _status = WarehouseTransferStatus.draft;
  List<WarehouseTransferLine> _lines = [];
  int _selectedRowIdx = 0;

  final TextEditingController _refCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _omniboxCtrl = TextEditingController();
  final FocusNode _omniboxFocus = FocusNode();
  final LayerLink _omniboxLayerLink = LayerLink();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  final Map<String, TextEditingController> _qtyCtrls = {};
  final Map<String, FocusNode> _qtyFocuses = {};

  final List<List<WarehouseTransferLine>> _undoStack = [];
  final List<List<WarehouseTransferLine>> _redoStack = [];

  OverlayEntry? _omniboxOverlay;
  List<WatadProduct> _suggestions = const [];
  int _highlightIdx = 0;

  ProductFastIndex? _cachedIndex;
  List<WatadProduct>? _indexedProducts;
  bool _modalOpen = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _status == WarehouseTransferStatus.draft) {
        _omniboxFocus.requestFocus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final warehouses = ref.read(warehousesProvider);
    final notifier = ref.read(warehouseTransfersProvider.notifier);
    final existing = widget.transferId != null
        ? notifier.byId(widget.transferId)
        : null;

    if (existing != null) {
      _docId = existing.id;
      _docCode = existing.code;
      _transferDate = existing.transferDate;
      _sourceWhId = existing.sourceWarehouseId;
      _destWhId = existing.destinationWarehouseId;
      _status = existing.status;
      _refCtrl.text = existing.referenceNumber ?? '';
      _notesCtrl.text = existing.notes ?? '';
      _lines = List.of(existing.lines);
    } else {
      final now = DateTime.now();
      _docCode = notifier.peekNextCode();
      _transferDate = DateTime(now.year, now.month, now.day);
      _sourceWhId = warehouses.length > 1
          ? warehouses[1].id
          : (warehouses.isNotEmpty ? warehouses.first.id : 'wh_2');
      _destWhId = warehouses.isNotEmpty ? warehouses.first.id : 'wh_1';
    }
    _syncLineControllers();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _removeOmniboxOverlay();
    _toast.dismiss();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    _omniboxCtrl.dispose();
    _omniboxFocus.dispose();
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    for (final f in _qtyFocuses.values) {
      f.dispose();
    }
    super.dispose();
  }

  bool get _isReadOnly => _status != WarehouseTransferStatus.draft;

  void _syncLineControllers() {
    final activeIds = _lines.map((l) => l.id).toSet();
    _qtyCtrls.removeWhere((k, v) {
      if (!activeIds.contains(k)) {
        v.dispose();
        return true;
      }
      return false;
    });
    _qtyFocuses.removeWhere((k, v) {
      if (!activeIds.contains(k)) {
        v.dispose();
        return true;
      }
      return false;
    });
    for (final l in _lines) {
      final txt = l.quantity % 1 == 0
          ? l.quantity.toStringAsFixed(0)
          : l.quantity.toStringAsFixed(2);
      final existingCtrl = _qtyCtrls[l.id];
      if (existingCtrl == null) {
        _qtyCtrls[l.id] = TextEditingController(text: txt);
        _qtyFocuses[l.id] = FocusNode();
      } else if (existingCtrl.text != txt && !_qtyFocuses[l.id]!.hasFocus) {
        existingCtrl.text = txt;
      }
    }
  }

  void _pushUndo() {
    _undoStack.add(List<WarehouseTransferLine>.of(_lines));
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _undo() {
    if (_isReadOnly || _undoStack.isEmpty) return;
    _redoStack.add(List<WarehouseTransferLine>.of(_lines));
    setState(() {
      _lines = _undoStack.removeLast();
      _syncLineControllers();
    });
  }

  void _redo() {
    if (_isReadOnly || _redoStack.isEmpty) return;
    _undoStack.add(List<WarehouseTransferLine>.of(_lines));
    setState(() {
      _lines = _redoStack.removeLast();
      _syncLineControllers();
    });
  }

  ProductFastIndex _ensureIndex(List<WatadProduct> products) {
    if (_cachedIndex != null && identical(_indexedProducts, products)) {
      return _cachedIndex!;
    }
    _indexedProducts = products;
    _cachedIndex = ProductFastIndex.fromProducts(products);
    return _cachedIndex!;
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted || _modalOpen) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape && _omniboxOverlay != null) {
      _removeOmniboxOverlay();
      return true;
    }
    if (_isReadOnly) return false;

    if (key == LogicalKeyboardKey.f2) {
      _omniboxFocus.requestFocus();
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      _openAdvancedSearch();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyS) {
      _saveDraft();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.enter) {
      _postTransfer();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyZ) {
      _undo();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyY) {
      _redo();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.delete && _lines.isNotEmpty) {
      final idx = _selectedRowIdx.clamp(0, _lines.length - 1);
      _removeLine(_lines[idx].id);
      return true;
    }
    return false;
  }

  void _addProductLine(WatadProduct p, {double qty = 1.0}) {
    if (_isReadOnly) return;
    if (p.type == WatadProductType.service) {
      _toast.show(
        context,
        message: 'الأصناف الخدمية لا تُنقل مخزنياً.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    _pushUndo();
    final units = ref.read(unitsProvider);
    final unitName = units
        .cast<dynamic>()
        .firstWhere((u) => u.id == p.baseUnit.unitId, orElse: () => null)
        ?.nameAr as String?;
    final barcode = p.baseUnit.barcodes.isNotEmpty
        ? p.baseUnit.barcodes.first.barcode
        : '';
    final srcLive = InventoryOpsEngine.liveWarehouseStock(p, _sourceWhId);

    final existingIdx = _lines.indexWhere((l) => l.productId == p.id);
    setState(() {
      if (existingIdx >= 0) {
        final cur = _lines[existingIdx];
        final nextQty = cur.quantity + qty;
        _lines[existingIdx] = cur.copyWith(
          quantity: nextQty,
          availableSourceStockAtEntry: srcLive,
        );
        _selectedRowIdx = existingIdx;
      } else {
        final lineId = ref.read(warehouseTransfersProvider.notifier).nextLineId();
        _lines.insert(
          0,
          WarehouseTransferLine(
            id: lineId,
            productId: p.id,
            productCode: p.itemCode,
            productName: p.nameAr,
            barcode: barcode,
            unitName: unitName ?? 'قطعة',
            availableSourceStockAtEntry: srcLive,
            quantity: qty,
            unitCostSnapshot: p.averageCost,
          ),
        );
        _selectedRowIdx = 0;
      }
      _syncLineControllers();
    });
  }

  void _removeLine(String id) {
    if (_isReadOnly) return;
    _pushUndo();
    setState(() {
      _lines.removeWhere((l) => l.id == id);
      if (_selectedRowIdx >= _lines.length) {
        _selectedRowIdx = math.max(0, _lines.length - 1);
      }
      _syncLineControllers();
    });
  }

  void _updateLineQty(String id, String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) return;
    final idx = _lines.indexWhere((l) => l.id == id);
    if (idx < 0) return;
    setState(() {
      _lines[idx] = _lines[idx].copyWith(quantity: math.max(0.0, parsed));
    });
  }

  void _pullLowStockCandidates() {
    if (_isReadOnly) return;
    if (_sourceWhId == _destWhId) {
      _toast.show(
        context,
        message: 'اختر مخزنين مختلفين لسحب النواقص.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    final products = ref.read(productsProvider).products;
    final candidates = InventoryOpsEngine.findLowStockTransferCandidates(
      products: products,
      sourceWarehouseId: _sourceWhId,
      destinationWarehouseId: _destWhId,
    );
    if (candidates.isEmpty) {
      _toast.show(
        context,
        message: 'لا توجد نواقص في المخزن المستلم تتوفر أرصدة لها في المرسل.',
        tone: WatadToastTone.info,
      );
      return;
    }
    _pushUndo();
    final units = ref.read(unitsProvider);
    final unitMap = {for (final u in units) u.id: u.nameAr};
    final notifier = ref.read(warehouseTransfersProvider.notifier);
    var added = 0;
    setState(() {
      for (final c in candidates) {
        if (_lines.any((l) => l.productId == c.product.id)) continue;
        final base = c.product.baseUnit;
        _lines.add(
          WarehouseTransferLine(
            id: notifier.nextLineId(),
            productId: c.product.id,
            productCode: c.product.itemCode,
            productName: c.product.nameAr,
            barcode: base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '',
            unitName: unitMap[base.unitId] ?? 'قطعة',
            availableSourceStockAtEntry: c.sourceQty,
            quantity: c.suggestedQty,
            unitCostSnapshot: c.product.averageCost,
            lineNotes: 'سحب نواقص تلقائي',
          ),
        );
        added++;
      }
      _syncLineControllers();
    });
    _toast.show(
      context,
      message: added > 0
          ? 'تم سحب $added صنف من نواقص المخزن المستلم.'
          : 'كل النواقص مضافة بالفعل في المستند.',
      tone: added > 0 ? WatadToastTone.success : WatadToastTone.info,
    );
  }

  List<WatadProduct> _findSuggestions(
    String raw,
    List<WatadProduct> products,
  ) {
    final parsed = InventoryOpsEngine.parseRapidEntry(raw);
    final q = parsed.query.toLowerCase();
    if (q.length < 2) return const [];
    final idx = _ensureIndex(products);
    final exact = idx.lookupExact(q);
    if (exact != null) return [exact.product];
    if (RegExp(r'^\d+$').hasMatch(q)) {
      final hits = <WatadProduct>[];
      for (final p in products) {
        if (!p.isActive) continue;
        final bar = p.units.any(
          (u) => u.barcodes.any((b) => b.barcode.toLowerCase().contains(q)),
        );
        if (p.itemCode.toLowerCase().contains(q) || bar) {
          hits.add(p);
          if (hits.length >= 8) break;
        }
      }
      return hits;
    }
    return idx.searchByName(q, limit: 8);
  }

  void _onOmniboxChanged(String q, List<WatadProduct> products) {
    final matches = _findSuggestions(q, products);
    setState(() {
      _suggestions = matches;
      _highlightIdx = 0;
    });
    if (matches.isNotEmpty) {
      _showOmniboxOverlay();
    } else {
      _removeOmniboxOverlay();
    }
  }

  void _submitOmnibox(String q, List<WatadProduct> products) {
    final parsed = InventoryOpsEngine.parseRapidEntry(q);
    if (parsed.query.isEmpty) return;
    final idx = _ensureIndex(products);
    final exact = idx.lookupExact(parsed.query);
    WatadProduct? picked = exact?.product;
    if (picked == null && _suggestions.isNotEmpty) {
      picked = _suggestions[_highlightIdx.clamp(0, _suggestions.length - 1)];
    }
    if (picked == null) {
      _toast.show(
        context,
        message: 'لم يتم العثور على صنف مطابق لـ "${parsed.query}"',
        tone: WatadToastTone.warning,
      );
      return;
    }
    _omniboxCtrl.clear();
    setState(() => _suggestions = const []);
    _removeOmniboxOverlay();
    _addProductLine(picked, qty: parsed.qty);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _omniboxFocus.requestFocus();
    });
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
        if (!mounted || _suggestions.isEmpty) return const SizedBox.shrink();
        final colors = context.watadColors;
        final textTheme = Theme.of(context).textTheme;
        final safeIdx = _highlightIdx.clamp(0, _suggestions.length - 1);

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
                        maxWidth: 440,
                        maxHeight: 260,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: _suggestions.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: colors.border),
                        itemBuilder: (_, i) {
                          final p = _suggestions[i];
                          final srcQty = InventoryOpsEngine.liveWarehouseStock(
                            p,
                            _sourceWhId,
                          );
                          return Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (_) {
                              final parsed = InventoryOpsEngine.parseRapidEntry(
                                _omniboxCtrl.text,
                              );
                              _omniboxCtrl.clear();
                              setState(() => _suggestions = const []);
                              _removeOmniboxOverlay();
                              _addProductLine(p, qty: parsed.qty);
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _omniboxFocus.requestFocus();
                              });
                            },
                            child: InkWell(
                              onTap: () {},
                              splashFactory: NoSplash.splashFactory,
                              child: Container(
                                color: i == safeIdx
                                    ? colors.indigo.tintBg
                                    : null,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      p.itemCode,
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.indigo.primary,
                                          fontWeight: FontWeight.w800,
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
                                    Text(
                                      'المرسل: ${_fmtQty(srcQty)}',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: srcQty > 0
                                              ? colors.emerald.primary
                                              : colors.rose.primary,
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
      builder: (_) => ProductAdvancedSearchDialog(warehouseId: _sourceWhId),
    );
    _modalOpen = false;
    if (picked != null && mounted) {
      _addProductLine(picked);
      _omniboxFocus.requestFocus();
    }
  }

  WarehouseTransfer _buildDraftObject() {
    final warehouses = ref.read(warehousesProvider);
    final srcName = warehouses
            .cast<dynamic>()
            .firstWhere((w) => w.id == _sourceWhId, orElse: () => null)
            ?.name as String? ??
        _sourceWhId;
    final dstName = warehouses
            .cast<dynamic>()
            .firstWhere((w) => w.id == _destWhId, orElse: () => null)
            ?.name as String? ??
        _destWhId;
    final now = DateTime.now();
    return WarehouseTransfer(
      id: _docId ?? '',
      code: _docId == null ? '' : _docCode,
      transferDate: _transferDate,
      sourceWarehouseId: _sourceWhId,
      sourceWarehouseName: srcName,
      destinationWarehouseId: _destWhId,
      destinationWarehouseName: dstName,
      status: _status,
      referenceNumber:
          _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      lines: List<WarehouseTransferLine>.unmodifiable(_lines),
      createdBy: 'طارق إبراهيم',
      createdAt: now,
      updatedAt: now,
    );
  }

  void _saveDraft() {
    if (_isReadOnly) return;
    final saved = ref
        .read(warehouseTransfersProvider.notifier)
        .saveDraft(_buildDraftObject());
    setState(() {
      _docId = saved.id;
      _docCode = saved.code;
      _status = saved.status;
    });
    _toast.show(
      context,
      message: 'تم حفظ المسودة ${saved.code}',
      tone: WatadToastTone.success,
    );
  }

  void _postTransfer() {
    if (_isReadOnly) return;
    final res = ref
        .read(warehouseTransfersProvider.notifier)
        .postDocument(_buildDraftObject());
    if (res.error != null) {
      _toast.show(
        context,
        message: res.error!,
        tone: WatadToastTone.error,
      );
      return;
    }
    final posted = res.posted!;
    setState(() {
      _docId = posted.id;
      _docCode = posted.code;
      _status = posted.status;
    });
    _toast.show(
      context,
      message: 'تم اعتماد وترحيل التحويل ${posted.code} بنجاح.',
      tone: WatadToastTone.success,
    );
  }

  String _fmtQty(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final warehouses = ref.watch(warehousesProvider);
    final products = ref.watch(productsProvider).products;
    final prodById = {for (final p in products) p.id: p};

    final totalQty = _lines.fold<double>(0.0, (s, l) => s + l.quantity);
    final totalCost = _lines.fold<double>(0.0, (s, l) => s + l.lineCostTotal);

    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Zone 1: Sticky Header Metadata Card
            Theme(
              data: Theme.of(context).copyWith(
                extensions: [colors, spacing.copyWith(controlHeight: 32.0)],
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AuditTagPill(
                          label: _docCode,
                          palette: colors.indigo,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _status == WarehouseTransferStatus.posted
                                ? colors.emerald.tintBg
                                : colors.panel,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: _status == WarehouseTransferStatus.posted
                                  ? colors.emerald.tintBorder
                                  : colors.borderStrong,
                            ),
                          ),
                          child: Text(
                            _status.labelAr,
                            style: textTheme.labelSmall?.copyWith(
                              color: _status == WarehouseTransferStatus.posted
                                  ? colors.emerald.primary
                                  : colors.textSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'أمر تحويل مخزني',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (_docId != null)
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'warehouse_transfer',
                            entityId: _docId!,
                            entityCode: _docCode,
                            entityTitle: 'تحويل مخزني $_docCode',
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SizedBox(
                          width: 185,
                          child: WatadDropdownField<String>(
                            label: 'المخزن المرسل (من)',
                            value: warehouses.any((w) => w.id == _sourceWhId)
                                ? _sourceWhId
                                : (warehouses.isNotEmpty
                                    ? warehouses.first.id
                                    : _sourceWhId),
                            items: [
                              for (final w in warehouses)
                                DropdownMenuItem(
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
                                : (v) {
                                    if (v != null) {
                                      setState(() => _sourceWhId = v);
                                    }
                                  },
                          ),
                        ),
                        SizedBox(
                          height: 36,
                          child: IconButton.outlined(
                            tooltip: 'تبديل المخزنين',
                            onPressed: _isReadOnly
                                ? null
                                : () => setState(() {
                                      final tmp = _sourceWhId;
                                      _sourceWhId = _destWhId;
                                      _destWhId = tmp;
                                    }),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          ),
                        ),
                        SizedBox(
                          width: 185,
                          child: WatadDropdownField<String>(
                            label: 'المخزن المستلم (إلى)',
                            value: warehouses.any((w) => w.id == _destWhId)
                                ? _destWhId
                                : (warehouses.isNotEmpty
                                    ? warehouses.first.id
                                    : _destWhId),
                            items: [
                              for (final w in warehouses)
                                DropdownMenuItem(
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
                                : (v) {
                                    if (v != null) {
                                      setState(() => _destWhId = v);
                                    }
                                  },
                          ),
                        ),
                        WatadLabeledField(
                          label: 'تاريخ التحويل',
                          child: InkWell(
                            onTap: _isReadOnly
                                ? null
                                : () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _transferDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2035),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() => _transferDate = picked);
                                    }
                                  },
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              width: 138,
                              height: 36,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: colors.panel,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: colors.borderStrong),
                              ),
                              alignment: Alignment.centerRight,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 14,
                                    color: colors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _fmtDate(_transferDate),
                                    style: context.tabularStyle(
                                      textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child: WatadTextField(
                            label: 'رقم المرجع',
                            controller: _refCtrl,
                            readOnly: _isReadOnly,
                            hintText: 'REQ-...',
                          ),
                        ),
                        SizedBox(
                          width: 220,
                          child: WatadTextField(
                            label: 'ملاحظات',
                            controller: _notesCtrl,
                            readOnly: _isReadOnly,
                            hintText: 'سبب أو تفاصيل التحويل...',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 2. Zone 2: Fast Item Entry Toolbar
            if (!_isReadOnly)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Wrap(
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
                          width: 310,
                          height: 36,
                          child: CallbackShortcuts(
                            bindings: {
                              const SingleActivator(
                                LogicalKeyboardKey.arrowDown,
                              ): () {
                                if (_suggestions.isEmpty) return;
                                setState(() {
                                  _highlightIdx = (_highlightIdx + 1) %
                                      _suggestions.length;
                                });
                                _omniboxOverlay?.markNeedsBuild();
                              },
                              const SingleActivator(
                                LogicalKeyboardKey.arrowUp,
                              ): () {
                                if (_suggestions.isEmpty) return;
                                setState(() {
                                  _highlightIdx = (_highlightIdx -
                                          1 +
                                          _suggestions.length) %
                                      _suggestions.length;
                                });
                                _omniboxOverlay?.markNeedsBuild();
                              },
                            },
                            child: Theme(
                              data: Theme.of(context).copyWith(
                                extensions: [
                                  colors,
                                  spacing.copyWith(controlHeight: 32.0),
                                ],
                              ),
                              child: WatadTextField(
                                controller: _omniboxCtrl,
                                focusNode: _omniboxFocus,
                                hintText:
                                    'F2: باركود أو 5*كود أو اسم الصنف...',
                                prefixIcon:
                                    const Icon(Icons.qr_code_scanner, size: 15),
                                onChanged: (v) =>
                                    _onOmniboxChanged(v, products),
                                onSubmitted: (v) =>
                                    _submitOmnibox(v, products),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: _openAdvancedSearch,
                        icon: const Icon(Icons.search, size: 15),
                        label: const Text('بحث متقدم (F3)'),
                      ),
                    ),
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: _pullLowStockCandidates,
                        icon: const Icon(Icons.auto_fix_high_outlined, size: 15),
                        label: const Text('سحب نواقص المخزن المستلم'),
                      ),
                    ),
                    IconButton(
                      tooltip: 'تراجع (Ctrl+Z)',
                      onPressed: _undoStack.isNotEmpty ? _undo : null,
                      icon: const Icon(Icons.undo_rounded, size: 17),
                    ),
                    IconButton(
                      tooltip: 'إعادة (Ctrl+Y)',
                      onPressed: _redoStack.isNotEmpty ? _redo : null,
                      icon: const Icon(Icons.redo_rounded, size: 17),
                    ),
                  ],
                ),
              ),

            // 3. Zone 3: Expanded Editable Grid inside RepaintBoundary
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  child: _lines.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.swap_horiz_outlined,
                                size: 38,
                                color: colors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'امسح باركود الصنف أو اضغط "سحب نواقص المخزن المستلم" لبدء التحويل',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 38,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: colors.panel,
                                border: Border(
                                  bottom: BorderSide(
                                    color: colors.borderStrong,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  _th('الكود', 82),
                                  Expanded(child: _thText('الصنف')),
                                  _th('متاح المرسل', 92),
                                  _th('رصيد المستلم', 92),
                                  _th('الكمية المحولة', 112),
                                  _th('الوحدة', 72),
                                  _th('تكلفة الوحدة', 100),
                                  _th('الإجمالي', 110),
                                  if (!_isReadOnly) _th('حذف', 48),
                                ],
                              ),
                            ),
                            Expanded(
                              child: RepaintBoundary(
                                child: ListView.separated(
                                  itemCount: _lines.length,
                                  separatorBuilder: (_, _) =>
                                      Divider(height: 1, color: colors.border),
                                  itemBuilder: (_, idx) {
                                    final l = _lines[idx];
                                    final liveP = prodById[l.productId];
                                    final srcAvail = liveP != null
                                        ? InventoryOpsEngine.liveWarehouseStock(
                                            liveP,
                                            _sourceWhId,
                                          )
                                        : l.availableSourceStockAtEntry;
                                    final dstLive = liveP != null
                                        ? InventoryOpsEngine.liveWarehouseStock(
                                            liveP,
                                            _destWhId,
                                          )
                                        : 0.0;
                                    final exceeds = l.quantity > srcAvail + 0.001;

                                    return InkWell(
                                      onTap: () =>
                                          setState(() => _selectedRowIdx = idx),
                                      splashFactory: NoSplash.splashFactory,
                                      child: Container(
                                        height: 46,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        color: exceeds
                                            ? colors.rose.tintBg
                                                .withValues(alpha: 0.55)
                                            : (_selectedRowIdx == idx
                                                ? colors.blue.tintBg
                                                    .withValues(alpha: 0.4)
                                                : null),
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 82,
                                              child: Text(
                                                l.productCode,
                                                style: context.tabularStyle(
                                                  textTheme.labelSmall?.copyWith(
                                                    color:
                                                        colors.indigo.primary,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                l.productName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 92,
                                              child: Text(
                                                _fmtQty(srcAvail),
                                                style: context.tabularStyle(
                                                  textTheme.bodySmall?.copyWith(
                                                    color: exceeds
                                                        ? colors.rose.primary
                                                        : colors
                                                            .emerald.primary,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 92,
                                              child: Text(
                                                _fmtQty(dstLive),
                                                style: context.tabularStyle(
                                                  textTheme.bodySmall?.copyWith(
                                                    color: colors.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 112,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                child: SizedBox(
                                                  height: 32,
                                                  child: TextField(
                                                    controller: _qtyCtrls[l.id],
                                                    focusNode: _qtyFocuses[l.id],
                                                    readOnly: _isReadOnly,
                                                    textAlign: TextAlign.center,
                                                    keyboardType:
                                                        const TextInputType
                                                            .numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                    style: context.tabularStyle(
                                                      textTheme.bodySmall
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: exceeds
                                                            ? colors
                                                                .rose.primary
                                                            : null,
                                                      ),
                                                    ),
                                                    decoration: InputDecoration(
                                                      isDense: true,
                                                      filled: true,
                                                      fillColor: colors.panel,
                                                      contentPadding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 6,
                                                        vertical: 6,
                                                      ),
                                                      border:
                                                          OutlineInputBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(5),
                                                        borderSide: BorderSide(
                                                          color: exceeds
                                                              ? colors
                                                                  .rose.primary
                                                              : colors
                                                                  .borderStrong,
                                                        ),
                                                      ),
                                                      enabledBorder:
                                                          OutlineInputBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(5),
                                                        borderSide: BorderSide(
                                                          color: exceeds
                                                              ? colors
                                                                  .rose.primary
                                                              : colors
                                                                  .borderStrong,
                                                        ),
                                                      ),
                                                    ),
                                                    onChanged: (v) =>
                                                        _updateLineQty(l.id, v),
                                                    onSubmitted: (_) =>
                                                        _omniboxFocus
                                                            .requestFocus(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 72,
                                              child: Text(
                                                l.unitName,
                                                textAlign: TextAlign.center,
                                                style: textTheme.labelSmall,
                                              ),
                                            ),
                                            SizedBox(
                                              width: 100,
                                              child: Text(
                                                '${WatadProduct.formatNumber(l.unitCostSnapshot)} ج.م',
                                                style: context.tabularStyle(
                                                  textTheme.bodySmall,
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 110,
                                              child: Text(
                                                '${WatadProduct.formatNumber(l.lineCostTotal)} ج.م',
                                                style: context.tabularStyle(
                                                  textTheme.bodySmall?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (!_isReadOnly)
                                              SizedBox(
                                                width: 48,
                                                child: IconButton(
                                                  tooltip: 'حذف (Ctrl+Delete)',
                                                  onPressed: () =>
                                                      _removeLine(l.id),
                                                  icon: Icon(
                                                    Icons.delete_outline,
                                                    size: 16,
                                                    color: colors.rose.primary,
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
            ),

            // 4. Zone 4: Pinned Bottom Summary Footer
            Container(
              key: const Key('warehouse_transfer_editor_bottom_footer'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(color: colors.borderStrong, width: 1),
                ),
              ),
              child: LayoutBuilder(
                builder: (_, cons) {
                  final wide = cons.maxWidth >= 980;
                  final stats = Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AuditTagPill(
                        label: 'الأصناف: ${_lines.length}',
                        palette: colors.blue,
                      ),
                      AuditTagPill(
                        label: 'إجمالي الوحدات: ${_fmtQty(totalQty)}',
                        palette: colors.teal,
                      ),
                      AuditTagPill(
                        label:
                            'القيمة بالتكلفة: ${WatadProduct.formatNumber(totalCost)} ج.م',
                        palette: colors.indigo,
                      ),
                    ],
                  );
                  final actions = Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    children: [
                      if (!_isReadOnly) ...[
                        SizedBox(
                          height: 36,
                          child: OutlinedButton.icon(
                            onPressed: _saveDraft,
                            icon: const Icon(Icons.save_outlined, size: 15),
                            label: const Text('حفظ كمسودة (Ctrl+S)'),
                          ),
                        ),
                        SizedBox(
                          height: 36,
                          child: FilledButton.icon(
                            onPressed: _postTransfer,
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.emerald.primary,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 15,
                            ),
                            label: const Text('اعتماد وترحيل (Ctrl+Enter)'),
                          ),
                        ),
                      ],
                    ],
                  );

                  if (wide) {
                    return Row(
                      children: [
                        Expanded(child: stats),
                        const SizedBox(width: 10),
                        actions,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      stats,
                      const SizedBox(height: 6),
                      actions,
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

  Widget _th(String label, double w) => SizedBox(width: w, child: _thText(label));

  Widget _thText(String label) => Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: context.watadColors.textSecondary,
            ),
      );
}
