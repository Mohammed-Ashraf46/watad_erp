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

/// Rapid-entry 4-zone editor for Stock Waste & Damage Adjustments (`WST...`).
class WasteAdjustmentEditorScreen extends ConsumerStatefulWidget {
  const WasteAdjustmentEditorScreen({
    super.key,
    this.tabId,
    this.adjustmentId,
  });

  final String? tabId;
  final String? adjustmentId;

  @override
  ConsumerState<WasteAdjustmentEditorScreen> createState() =>
      _WasteAdjustmentEditorScreenState();
}

class _WasteAdjustmentEditorScreenState
    extends ConsumerState<WasteAdjustmentEditorScreen> {
  static const int _maxUndoDepth = 30;
  static const Object _omniboxTapGroup = Object();

  String? _docId;
  late String _docCode;
  late DateTime _adjustmentDate;
  late String _warehouseId;
  WasteReason _defaultReason = WasteReason.damaged;
  WasteAdjustmentStatus _status = WasteAdjustmentStatus.draft;
  List<WasteAdjustmentLine> _lines = [];
  int _selectedRowIdx = 0;

  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _omniboxCtrl = TextEditingController();
  final FocusNode _omniboxFocus = FocusNode();
  final LayerLink _omniboxLayerLink = LayerLink();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  final Map<String, TextEditingController> _qtyCtrls = {};
  final Map<String, TextEditingController> _batchCtrls = {};
  final Map<String, FocusNode> _qtyFocuses = {};

  final List<List<WasteAdjustmentLine>> _undoStack = [];
  final List<List<WasteAdjustmentLine>> _redoStack = [];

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
      if (mounted && _status == WasteAdjustmentStatus.draft) {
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
    final notifier = ref.read(wasteAdjustmentsProvider.notifier);
    final existing = widget.adjustmentId != null
        ? notifier.byId(widget.adjustmentId)
        : null;

    if (existing != null) {
      _docId = existing.id;
      _docCode = existing.code;
      _adjustmentDate = existing.adjustmentDate;
      _warehouseId = existing.warehouseId;
      _defaultReason = existing.defaultReason;
      _status = existing.status;
      _notesCtrl.text = existing.notes ?? '';
      _lines = List.of(existing.lines);
    } else {
      final now = DateTime.now();
      _docCode = notifier.peekNextCode();
      _adjustmentDate = DateTime(now.year, now.month, now.day);
      _warehouseId = warehouses.isNotEmpty ? warehouses.first.id : 'wh_1';
    }
    _syncLineControllers();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _removeOmniboxOverlay();
    _toast.dismiss();
    _notesCtrl.dispose();
    _omniboxCtrl.dispose();
    _omniboxFocus.dispose();
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    for (final c in _batchCtrls.values) {
      c.dispose();
    }
    for (final f in _qtyFocuses.values) {
      f.dispose();
    }
    super.dispose();
  }

  bool get _isReadOnly => _status != WasteAdjustmentStatus.draft;

  void _syncLineControllers() {
    final activeIds = _lines.map((l) => l.id).toSet();
    _qtyCtrls.removeWhere((k, v) {
      if (!activeIds.contains(k)) {
        v.dispose();
        return true;
      }
      return false;
    });
    _batchCtrls.removeWhere((k, v) {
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
      final existingQty = _qtyCtrls[l.id];
      if (existingQty == null) {
        _qtyCtrls[l.id] = TextEditingController(text: txt);
        _batchCtrls[l.id] = TextEditingController(text: l.batchNumber ?? '');
        _qtyFocuses[l.id] = FocusNode();
      } else {
        if (existingQty.text != txt && !_qtyFocuses[l.id]!.hasFocus) {
          existingQty.text = txt;
        }
      }
    }
  }

  void _pushUndo() {
    _undoStack.add(List<WasteAdjustmentLine>.of(_lines));
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _undo() {
    if (_isReadOnly || _undoStack.isEmpty) return;
    _redoStack.add(List<WasteAdjustmentLine>.of(_lines));
    setState(() {
      _lines = _undoStack.removeLast();
      _syncLineControllers();
    });
  }

  void _redo() {
    if (_isReadOnly || _redoStack.isEmpty) return;
    _undoStack.add(List<WasteAdjustmentLine>.of(_lines));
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
      _postAdjustment();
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
        message: 'الأصناف الخدمية لا تسجل كـ هالك مخزني.',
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
    final live = InventoryOpsEngine.liveWarehouseStock(p, _warehouseId);

    final existingIdx = _lines.indexWhere((l) => l.productId == p.id);
    setState(() {
      if (existingIdx >= 0) {
        final cur = _lines[existingIdx];
        _lines[existingIdx] = cur.copyWith(
          quantity: cur.quantity + qty,
          availableStockAtEntry: live,
        );
        _selectedRowIdx = existingIdx;
      } else {
        final lineId = ref.read(wasteAdjustmentsProvider.notifier).nextLineId();
        _lines.insert(
          0,
          WasteAdjustmentLine(
            id: lineId,
            productId: p.id,
            productCode: p.itemCode,
            productName: p.nameAr,
            barcode: barcode,
            unitName: unitName ?? 'قطعة',
            availableStockAtEntry: live,
            quantity: qty,
            unitCostSnapshot: p.averageCost,
            reason: _defaultReason,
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
                          final avail = InventoryOpsEngine.liveWarehouseStock(
                            p,
                            _warehouseId,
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
                                    ? colors.rose.tintBg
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
                                          color: colors.rose.primary,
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
                                      'الرصيد: ${_fmtQty(avail)}',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.textSecondary,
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
      builder: (_) => ProductAdvancedSearchDialog(warehouseId: _warehouseId),
    );
    _modalOpen = false;
    if (picked != null && mounted) {
      _addProductLine(picked);
      _omniboxFocus.requestFocus();
    }
  }

  WasteAdjustment _buildDraftObject() {
    final warehouses = ref.read(warehousesProvider);
    final whName = warehouses
            .cast<dynamic>()
            .firstWhere((w) => w.id == _warehouseId, orElse: () => null)
            ?.name as String? ??
        _warehouseId;
    final now = DateTime.now();
    return WasteAdjustment(
      id: _docId ?? '',
      code: _docId == null ? '' : _docCode,
      adjustmentDate: _adjustmentDate,
      warehouseId: _warehouseId,
      warehouseName: whName,
      defaultReason: _defaultReason,
      status: _status,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      lines: List<WasteAdjustmentLine>.unmodifiable(_lines),
      createdBy: 'طارق إبراهيم',
      createdAt: now,
      updatedAt: now,
    );
  }

  void _saveDraft() {
    if (_isReadOnly) return;
    final saved = ref
        .read(wasteAdjustmentsProvider.notifier)
        .saveDraft(_buildDraftObject());
    setState(() {
      _docId = saved.id;
      _docCode = saved.code;
      _status = saved.status;
    });
    _toast.show(
      context,
      message: 'تم حفظ مسودة الهالك ${saved.code}',
      tone: WatadToastTone.success,
    );
  }

  void _postAdjustment() {
    if (_isReadOnly) return;
    final res = ref
        .read(wasteAdjustmentsProvider.notifier)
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
      message: 'تم اعتماد وخصم الهالك ${posted.code} بنجاح.',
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
    final totalLoss = _lines.fold<double>(0.0, (s, l) => s + l.lineCostTotal);

    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Zone 1: Sticky Header Card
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
                          palette: colors.rose,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _status == WasteAdjustmentStatus.posted
                                ? colors.emerald.tintBg
                                : colors.panel,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: _status == WasteAdjustmentStatus.posted
                                  ? colors.emerald.tintBorder
                                  : colors.borderStrong,
                            ),
                          ),
                          child: Text(
                            _status.labelAr,
                            style: textTheme.labelSmall?.copyWith(
                              color: _status == WasteAdjustmentStatus.posted
                                  ? colors.emerald.primary
                                  : colors.textSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'تسوية هالك وتالف مخزني',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (_docId != null)
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'waste_adjustment',
                            entityId: _docId!,
                            entityCode: _docCode,
                            entityTitle: 'تسوية هالك $_docCode',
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
                          width: 200,
                          child: WatadDropdownField<String>(
                            label: 'المخزن المتأثر',
                            value: warehouses.any((w) => w.id == _warehouseId)
                                ? _warehouseId
                                : (warehouses.isNotEmpty
                                    ? warehouses.first.id
                                    : _warehouseId),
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
                                      setState(() => _warehouseId = v);
                                    }
                                  },
                          ),
                        ),
                        WatadLabeledField(
                          label: 'تاريخ التسوية',
                          child: InkWell(
                            onTap: _isReadOnly
                                ? null
                                : () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _adjustmentDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2035),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() => _adjustmentDate = picked);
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
                                    _fmtDate(_adjustmentDate),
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
                          width: 185,
                          child: WatadDropdownField<WasteReason>(
                            label: 'السبب الافتراضي',
                            value: _defaultReason,
                            items: [
                              for (final r in WasteReason.values)
                                DropdownMenuItem(
                                  value: r,
                                  child: Text(
                                    r.arabicLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: _isReadOnly
                                ? null
                                : (r) {
                                    if (r != null) {
                                      setState(() => _defaultReason = r);
                                    }
                                  },
                          ),
                        ),
                        SizedBox(
                          width: 260,
                          child: WatadTextField(
                            label: 'ملاحظات المحضر',
                            controller: _notesCtrl,
                            readOnly: _isReadOnly,
                            hintText: 'تفاصيل الفرز أو رقم المحضر...',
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
                          width: 320,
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
                                    'F2: باركود أو 5*كود أو اسم الصنف التالف...',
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
                                Icons.delete_sweep_outlined,
                                size: 38,
                                color: colors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'امسح باركود الصنف التالف أو منتهي الصلاحية لتسجيل الكمية',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      : LayoutBuilder(
                          builder: (_, cons) {
                            const minW = 860.0;
                            final tableW = math.max(cons.maxWidth, minW);
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: tableW,
                                height: cons.maxHeight,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      height: 38,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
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
                                          _th('الكود', 80),
                                          Expanded(child: _thText('الصنف')),
                                          _th('الرصيد المتاح', 88),
                                          _th('الكمية التالفة', 102),
                                          _th('السبب', 160),
                                          _th('التشغيلة / ملاحظة', 135),
                                          _th('التكلفة', 88),
                                          _th('الخسارة', 105),
                                          if (!_isReadOnly) _th('حذف', 44),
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
                                    final avail = liveP != null
                                        ? InventoryOpsEngine.liveWarehouseStock(
                                            liveP,
                                            _warehouseId,
                                          )
                                        : l.availableStockAtEntry;
                                    final exceeds = l.quantity > avail + 0.001;

                                    return InkWell(
                                      onTap: () =>
                                          setState(() => _selectedRowIdx = idx),
                                      splashFactory: NoSplash.splashFactory,
                                      child: Container(
                                        height: 48,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        color: exceeds
                                            ? colors.rose.tintBg
                                                .withValues(alpha: 0.55)
                                            : (_selectedRowIdx == idx
                                                ? colors.blue.tintBg
                                                    .withValues(alpha: 0.35)
                                                : null),
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 80,
                                              child: Text(
                                                l.productCode,
                                                style: context.tabularStyle(
                                                  textTheme.labelSmall?.copyWith(
                                                    color: colors.rose.primary,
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
                                              width: 88,
                                              child: Text(
                                                _fmtQty(avail),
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
                                              width: 102,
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
                                                        color:
                                                            colors.rose.primary,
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
                                                    onChanged: (v) {
                                                      final q = double.tryParse(
                                                        v.trim(),
                                                      );
                                                      if (q == null) return;
                                                      setState(() {
                                                        _lines[idx] = l.copyWith(
                                                          quantity:
                                                              math.max(0.0, q),
                                                        );
                                                      });
                                                    },
                                                    onSubmitted: (_) =>
                                                        _omniboxFocus
                                                            .requestFocus(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 160,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                child: Container(
                                                  height: 32,
                                                  padding: const EdgeInsets
                                                      .symmetric(horizontal: 6),
                                                  decoration: BoxDecoration(
                                                    color: colors.panel,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      5,
                                                    ),
                                                    border: Border.all(
                                                      color: colors.border,
                                                    ),
                                                  ),
                                                  child: DropdownButtonHideUnderline(
                                                    child:
                                                        DropdownButton<WasteReason>(
                                                      value: l.reason,
                                                      isExpanded: true,
                                                      isDense: true,
                                                      items: [
                                                        for (final r
                                                            in WasteReason
                                                                .values)
                                                          DropdownMenuItem(
                                                            value: r,
                                                            child: Text(
                                                              r.arabicLabel,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: textTheme
                                                                  .labelSmall,
                                                            ),
                                                          ),
                                                      ],
                                                      onChanged: _isReadOnly
                                                          ? null
                                                          : (r) {
                                                              if (r != null) {
                                                                setState(() {
                                                                  _lines[idx] =
                                                                      l.copyWith(
                                                                    reason: r,
                                                                  );
                                                                });
                                                              }
                                                            },
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 135,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                child: SizedBox(
                                                  height: 32,
                                                  child: TextField(
                                                    controller:
                                                        _batchCtrls[l.id],
                                                    readOnly: _isReadOnly,
                                                    style: textTheme.labelSmall,
                                                    decoration: InputDecoration(
                                                      isDense: true,
                                                      hintText: 'تشغيلة...',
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
                                                          color: colors.border,
                                                        ),
                                                      ),
                                                      enabledBorder:
                                                          OutlineInputBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(5),
                                                        borderSide: BorderSide(
                                                          color: colors.border,
                                                        ),
                                                      ),
                                                    ),
                                                    onChanged: (v) {
                                                      setState(() {
                                                        _lines[idx] = l.copyWith(
                                                          batchNumber:
                                                              v.trim().isEmpty
                                                                  ? null
                                                                  : v.trim(),
                                                          clearBatchNumber:
                                                              v.trim().isEmpty,
                                                        );
                                                      });
                                                    },
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 88,
                                              child: Text(
                                                '${WatadProduct.formatNumber(l.unitCostSnapshot)} ج.م',
                                                style: context.tabularStyle(
                                                  textTheme.bodySmall,
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 105,
                                              child: Text(
                                                '${WatadProduct.formatNumber(l.lineCostTotal)} ج.م',
                                                style: context.tabularStyle(
                                                  textTheme.bodySmall?.copyWith(
                                                    color: colors.rose.primary,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (!_isReadOnly)
                                              SizedBox(
                                                width: 44,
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
                    );
                  },
                ),
              ),
            ),
          ),

            // 4. Zone 4: Pinned Bottom Summary Footer
            Container(
              key: const Key('waste_adjustment_editor_bottom_footer'),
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
                        label: 'الكمية المهدورة: ${_fmtQty(totalQty)}',
                        palette: colors.amber,
                      ),
                      AuditTagPill(
                        label:
                            'إجمالي الخسارة: ${WatadProduct.formatNumber(totalLoss)} ج.م',
                        palette: colors.rose,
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
                            onPressed: _postAdjustment,
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.rose.primary,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 15,
                            ),
                            label: const Text(
                              'اعتماد وخصم من المخزون (Ctrl+Enter)',
                            ),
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
