import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';
import '../../reports/presentation/widgets/watad_report_chrome.dart';
import '../engine/inventory_ops_engine.dart';
import '../engine/stocktake_engine.dart';
import '../models/stocktake_models.dart';
import '../providers/stocktakes_provider.dart';

enum _StocktakeLineFilter {
  all('الكل'),
  counted('تم عدّها'),
  uncounted('لم تُعد بعد'),
  variancesOnly('بها فروقات فقط');

  const _StocktakeLineFilter(this.labelAr);
  final String labelAr;
}

/// Rapid-entry 4-zone Barcode Stocktaking Editor (`STK...`) supporting
/// full/hierarchy/manual snapshotting, cumulative vs overwrite scanning,
/// Blind Count Mode, Mark-Uncounted-as-Zero, Undo/Redo, and delta-based posting.
class StocktakeEditorScreen extends ConsumerStatefulWidget {
  const StocktakeEditorScreen({
    super.key,
    this.tabId,
    this.sessionId,
  });

  final String? tabId;
  final String? sessionId;

  @override
  ConsumerState<StocktakeEditorScreen> createState() =>
      _StocktakeEditorScreenState();
}

class _StocktakeEditorScreenState extends ConsumerState<StocktakeEditorScreen> {
  static const int _maxUndoDepth = 30;
  static const Object _omniboxTapGroup = Object();

  String? _docId;
  late String _docCode;
  late DateTime _sessionDate;
  late String _warehouseId;
  StocktakeScopeType _scopeType = StocktakeScopeType.fullWarehouse;
  MerchandiseFilterSelection _hierarchyScope =
      const MerchandiseFilterSelection();
  bool _blindCountMode = false;
  bool _cumulativeScanMode = true;
  StocktakeStatus _status = StocktakeStatus.draft;
  List<StocktakeLine> _lines = [];
  _StocktakeLineFilter _lineFilter = _StocktakeLineFilter.all;
  String? _highlightedLineId;
  int _selectedRowIdx = 0;

  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _omniboxCtrl = TextEditingController();
  final FocusNode _omniboxFocus = FocusNode();
  final LayerLink _omniboxLayerLink = LayerLink();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  final Map<String, TextEditingController> _qtyCtrls = {};
  final Map<String, FocusNode> _qtyFocuses = {};

  final List<List<StocktakeLine>> _undoStack = [];
  final List<List<StocktakeLine>> _redoStack = [];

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
      if (mounted && !_isReadOnly) _omniboxFocus.requestFocus();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final warehouses = ref.read(warehousesProvider);
    final notifier = ref.read(stocktakesProvider.notifier);
    final existing =
        widget.sessionId != null ? notifier.byId(widget.sessionId) : null;

    if (existing != null) {
      _docId = existing.id;
      _docCode = existing.code;
      _sessionDate = existing.sessionDate;
      _warehouseId = existing.warehouseId;
      _scopeType = existing.scopeType;
      _hierarchyScope = MerchandiseFilterSelection(
        sectorId: existing.scopeSectorId,
        departmentId: existing.scopeDepartmentId,
        groupId: existing.scopeGroupId,
      );
      _blindCountMode = existing.blindCountMode;
      _status = existing.status;
      _notesCtrl.text = existing.notes ?? '';
      _lines = List.of(existing.lines);
    } else {
      final now = DateTime.now();
      _docCode = notifier.peekNextCode();
      _sessionDate = DateTime(now.year, now.month, now.day);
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
    for (final f in _qtyFocuses.values) {
      f.dispose();
    }
    super.dispose();
  }

  bool get _isReadOnly =>
      _status == StocktakeStatus.posted || _status == StocktakeStatus.cancelled;

  bool get _hideSystemAndVariances =>
      _blindCountMode && _status != StocktakeStatus.posted;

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
      final txt = l.isCounted
          ? (l.countedQty % 1 == 0
              ? l.countedQty.toStringAsFixed(0)
              : l.countedQty.toStringAsFixed(2))
          : '';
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
    _undoStack.add(List<StocktakeLine>.of(_lines));
    if (_undoStack.length > _maxUndoDepth) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _undo() {
    if (_isReadOnly || _undoStack.isEmpty) return;
    _redoStack.add(List<StocktakeLine>.of(_lines));
    setState(() {
      _lines = _undoStack.removeLast();
      _syncLineControllers();
    });
  }

  void _redo() {
    if (_isReadOnly || _redoStack.isEmpty) return;
    _undoStack.add(List<StocktakeLine>.of(_lines));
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
      _postSession();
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
    if (isCtrl && key == LogicalKeyboardKey.delete) {
      final visible = _visibleLines();
      if (visible.isNotEmpty) {
        final idx = _selectedRowIdx.clamp(0, visible.length - 1);
        _removeLine(visible[idx].id);
      }
      return true;
    }
    return false;
  }

  void _loadScopeLines() {
    if (_isReadOnly) return;
    if (_scopeType == StocktakeScopeType.manualSelection) {
      _toast.show(
        context,
        message: 'النطاق يدوي — امسح الأصناف بالباركود أو عبر F3.',
        tone: WatadToastTone.info,
      );
      return;
    }
    final products = ref.read(productsProvider).products;
    final resolver = ref.read(merchandiseHierarchyProvider);
    final units = ref.read(unitsProvider);
    final notifier = ref.read(stocktakesProvider.notifier);

    _pushUndo();
    final built = StocktakeEngine.buildLinesFromScope(
      products: products,
      warehouseId: _warehouseId,
      scopeType: _scopeType,
      resolver: resolver,
      units: units,
      sectorId: _hierarchyScope.sectorId,
      departmentId: _hierarchyScope.departmentId,
      groupId: _hierarchyScope.groupId,
      idGenerator: notifier.nextLineId,
    );
    setState(() {
      _lines = built;
      if (_status == StocktakeStatus.draft && built.isNotEmpty) {
        _status = StocktakeStatus.counting;
      }
      _syncLineControllers();
    });
    _toast.show(
      context,
      message: 'تم تحميل ${built.length} صنف من نطاق الجرد.',
      tone: WatadToastTone.success,
    );
  }

  void _applyScannedProduct(WatadProduct p, {double qty = 1.0}) {
    if (_isReadOnly) return;
    if (p.type == WatadProductType.service) {
      _toast.show(
        context,
        message: 'الأصناف الخدمية لا تدخل في الجرد الفعلي.',
        tone: WatadToastTone.warning,
      );
      return;
    }

    _pushUndo();
    final resolver = ref.read(merchandiseHierarchyProvider);
    final units = ref.read(unitsProvider);
    final notifier = ref.read(stocktakesProvider.notifier);
    final res = StocktakeEngine.applyBarcodeScanToLines(
      lines: _lines,
      product: p,
      qty: qty,
      cumulative: _cumulativeScanMode,
      warehouseId: _warehouseId,
      resolver: resolver,
      units: units,
      idGenerator: notifier.nextLineId,
    );
    setState(() {
      _lines = res.lines;
      if (_status == StocktakeStatus.draft) {
        _status = StocktakeStatus.counting;
      }
      _highlightedLineId = res.lines[res.targetIndex].id;
      _syncLineControllers();
    });

    if (res.wasUnexpectedAdded) {
      _toast.show(
        context,
        message: 'تمت إضافة "${p.nameAr}" كصنف مفاجئ للجرد (${_fmtQty(qty)}).',
        tone: WatadToastTone.info,
      );
    }
  }

  void _removeLine(String lineId) {
    if (_isReadOnly) return;
    _pushUndo();
    setState(() {
      _lines.removeWhere((l) => l.id == lineId);
      _syncLineControllers();
    });
  }

  Future<void> _confirmMarkUncountedAsZero() async {
    if (_isReadOnly) return;
    final uncountedCount = _lines.where((l) => !l.isCounted).length;
    if (uncountedCount == 0) {
      _toast.show(
        context,
        message: 'جميع الأصناف بالجلسة تم عدّها بالفعل.',
        tone: WatadToastTone.info,
      );
      return;
    }
    _modalOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.watadColors;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: c.surface,
            title: const Text('تصفير الأصناف غير المعدودة'),
            content: Text(
              'سيتم تسجيل الكمية الفعلية = 0 لعدد ($uncountedCount) صنف لم يتم عدّها بعد. هل تريد المتابعة؟',
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('تراجع'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('تأكيد التصفير'),
              ),
            ],
          ),
        );
      },
    );
    _modalOpen = false;
    if (ok == true && mounted) {
      _pushUndo();
      setState(() {
        _lines = StocktakeEngine.markUncountedAsZero(_lines);
        _syncLineControllers();
      });
      _toast.show(
        context,
        message: 'تم تسجيل $uncountedCount صنف غير معدود برصيد 0.',
        tone: WatadToastTone.success,
      );
    }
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
    _applyScannedProduct(picked, qty: parsed.qty);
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
                        maxWidth: 420,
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
                          return Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (_) {
                              final parsed = InventoryOpsEngine.parseRapidEntry(
                                _omniboxCtrl.text,
                              );
                              _omniboxCtrl.clear();
                              setState(() => _suggestions = const []);
                              _removeOmniboxOverlay();
                              _applyScannedProduct(p, qty: parsed.qty);
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _omniboxFocus.requestFocus();
                              });
                            },
                            child: InkWell(
                              onTap: () {},
                              splashFactory: NoSplash.splashFactory,
                              child: Container(
                                color: i == safeIdx
                                    ? colors.blue.tintBg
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
                                          color: colors.blue.primary,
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
      _applyScannedProduct(picked);
      _omniboxFocus.requestFocus();
    }
  }

  StocktakeSession _buildSessionObject() {
    final warehouses = ref.read(warehousesProvider);
    final whName = warehouses
            .cast<dynamic>()
            .firstWhere((w) => w.id == _warehouseId, orElse: () => null)
            ?.name as String? ??
        _warehouseId;
    final resolver = ref.read(merchandiseHierarchyProvider);
    String scopeLabel = _scopeType.labelAr;
    if (_scopeType == StocktakeScopeType.merchandiseHierarchy &&
        !_hierarchyScope.isEmpty) {
      final deepestId = _hierarchyScope.groupId ??
          _hierarchyScope.departmentId ??
          _hierarchyScope.sectorId;
      final node = deepestId != null ? resolver.byId(deepestId) : null;
      if (node != null) scopeLabel = node.nameAr;
    }

    final now = DateTime.now();
    return StocktakeSession(
      id: _docId ?? '',
      code: _docId == null ? '' : _docCode,
      sessionDate: _sessionDate,
      warehouseId: _warehouseId,
      warehouseName: whName,
      scopeType: _scopeType,
      scopeSectorId: _hierarchyScope.sectorId,
      scopeDepartmentId: _hierarchyScope.departmentId,
      scopeGroupId: _hierarchyScope.groupId,
      scopeLabel: scopeLabel,
      blindCountMode: _blindCountMode,
      status: _status,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      lines: List<StocktakeLine>.unmodifiable(_lines),
      createdBy: 'طارق إبراهيم',
      createdAt: now,
      updatedAt: now,
    );
  }

  void _saveDraft() {
    if (_isReadOnly) return;
    final saved = ref
        .read(stocktakesProvider.notifier)
        .saveDraft(_buildSessionObject());
    setState(() {
      _docId = saved.id;
      _docCode = saved.code;
      _status = saved.status;
    });
    _toast.show(
      context,
      message: 'تم حفظ جلسة الجرد ${saved.code}',
      tone: WatadToastTone.success,
    );
  }

  void _postSession() {
    if (_isReadOnly) return;
    final res = ref
        .read(stocktakesProvider.notifier)
        .postSession(_buildSessionObject());
    if (res.error != null) {
      _toast.show(context, message: res.error!, tone: WatadToastTone.error);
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
      message: 'تم اعتماد وترحيل التسوية الجردية ${posted.code} بنجاح.',
      tone: WatadToastTone.success,
    );
  }

  List<StocktakeLine> _visibleLines() {
    final effectiveFilter = _hideSystemAndVariances &&
            _lineFilter == _StocktakeLineFilter.variancesOnly
        ? _StocktakeLineFilter.all
        : _lineFilter;
    return switch (effectiveFilter) {
      _StocktakeLineFilter.all => _lines,
      _StocktakeLineFilter.counted => _lines.where((l) => l.isCounted).toList(),
      _StocktakeLineFilter.uncounted =>
        _lines.where((l) => !l.isCounted).toList(),
      _StocktakeLineFilter.variancesOnly =>
        _lines.where((l) => l.isCounted && l.varianceQty.abs() > 0.0001).toList(),
    };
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

    final visibleLines = _visibleLines();
    final countedCount = _lines.where((l) => l.isCounted).length;
    final netVarQty = _lines.fold<double>(0.0, (s, l) => s + l.varianceQty);
    final netVarCost =
        _lines.fold<double>(0.0, (s, l) => s + l.varianceCostValue);
    final hideSys = _hideSystemAndVariances;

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
                        AuditTagPill(label: _docCode, palette: colors.blue),
                        const SizedBox(width: 8),
                        AuditTagPill(
                          label: _status.labelAr,
                          palette: _status.colorKey.resolve(colors),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'جلسة جرد فعلي بالباركود',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (_docId != null)
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'stocktake_session',
                            entityId: _docId!,
                            entityCode: _docCode,
                            entityTitle: 'جلسة جرد $_docCode',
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
                          width: 175,
                          child: WatadDropdownField<String>(
                            label: 'المخزن',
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
                        SizedBox(
                          width: 195,
                          child: WatadDropdownField<StocktakeScopeType>(
                            label: 'نطاق الجرد',
                            value: _scopeType,
                            items: [
                              for (final sc in StocktakeScopeType.values)
                                DropdownMenuItem(
                                  value: sc,
                                  child: Text(
                                    sc.labelAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: _isReadOnly
                                ? null
                                : (v) {
                                    if (v != null) {
                                      setState(() => _scopeType = v);
                                    }
                                  },
                          ),
                        ),
                        if (_scopeType ==
                            StocktakeScopeType.merchandiseHierarchy)
                          WatadMerchandiseFilterBar(
                            selection: _hierarchyScope,
                            onChanged: (sel) =>
                                setState(() => _hierarchyScope = sel),
                            showLabels: true,
                            itemWidthOverride: 138,
                          ),
                        if (!_isReadOnly &&
                            _scopeType != StocktakeScopeType.manualSelection)
                          SizedBox(
                            height: 36,
                            child: OutlinedButton.icon(
                              onPressed: _loadScopeLines,
                              icon: const Icon(Icons.download_outlined, size: 15),
                              label: const Text('تحميل أصناف النطاق'),
                            ),
                          ),
                        WatadLabeledField(
                          label: 'تاريخ الجرد',
                          child: InkWell(
                            onTap: _isReadOnly
                                ? null
                                : () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _sessionDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2035),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() => _sessionDate = picked);
                                    }
                                  },
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              width: 132,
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
                                    _fmtDate(_sessionDate),
                                    style: context.tabularStyle(
                                      textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        WatadReportTogglePill(
                          label: 'وضع الجرد الأعمى (إخفاء الدفتري والفروقات)',
                          active: _blindCountMode,
                          onTap: _isReadOnly
                              ? () {}
                              : () => setState(
                                    () => _blindCountMode = !_blindCountMode,
                                  ),
                        ),
                        SizedBox(
                          width: 210,
                          child: WatadTextField(
                            label: 'ملاحظات',
                            controller: _notesCtrl,
                            readOnly: _isReadOnly,
                            hintText: 'فريق الجرد / تفاصيل...',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 2. Zone 2: Rapid Scanner Bar & Line Status Filters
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
                          width: 290,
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
                                    'F2: مسح باركود أو 5*كود للجرد...',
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
                    WatadReportTogglePill(
                      label: _cumulativeScanMode
                          ? 'إضافة تراكمية بالمسح'
                          : 'استبدال الكمية',
                      active: _cumulativeScanMode,
                      onTap: () => setState(
                        () => _cumulativeScanMode = !_cumulativeScanMode,
                      ),
                    ),
                    for (final f in _StocktakeLineFilter.values)
                      if (!(hideSys &&
                          f == _StocktakeLineFilter.variancesOnly))
                        InkWell(
                          onTap: () => setState(() => _lineFilter = f),
                          splashFactory: NoSplash.splashFactory,
                          borderRadius: BorderRadius.circular(5),
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: _lineFilter == f
                                  ? colors.accentSubtle
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: _lineFilter == f
                                    ? colors.accent
                                    : colors.border,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              f.labelAr,
                              style: textTheme.labelSmall?.copyWith(
                                fontWeight: _lineFilter == f
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: _lineFilter == f
                                    ? colors.accent
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: _confirmMarkUncountedAsZero,
                        icon: const Icon(Icons.exposure_zero, size: 16),
                        label: const Text('تصفير غير المعدود'),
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

            // 3. Zone 3: Expanded Editable Stocktake Grid inside RepaintBoundary
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  child: visibleLines.isEmpty
                      ? Center(
                          child: Text(
                            _lines.isEmpty
                                ? 'اضغط "تحميل أصناف النطاق" أو امسح باركود أي صنف لبدء الجرد'
                                : 'لا توجد أصناف مطابقة للفلتر المحدد.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (_, cons) => SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: math.max(
                                cons.maxWidth,
                                hideSys ? 760.0 : 1020.0,
                              ),
                              height: cons.maxHeight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                        _th('الباركود', 110),
                                        _th('الوحدة', 68),
                                        if (!hideSys) _th('الدفتري', 82),
                                        _th('العد الفعلي', 108),
                                        _th('الحالة', 96),
                                        if (!hideSys) ...[
                                          _th('الفرق', 82),
                                          _th('قيمة الفرق', 108),
                                        ],
                                        if (!_isReadOnly) _th('حذف', 44),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: RepaintBoundary(
                                      child: ListView.separated(
                                        itemCount: visibleLines.length,
                                        separatorBuilder: (_, _) => Divider(
                                          height: 1,
                                          color: colors.border,
                                        ),
                                        itemBuilder: (_, idx) {
                                          final l = visibleLines[idx];
                                          final v = l.varianceQty;
                                          final isFlash =
                                              _highlightedLineId == l.id;
                                          final statusText = hideSys
                                              ? (l.isCounted ? 'تم العد' : 'لم يُعد')
                                              : (!l.isCounted
                                                  ? 'لم يُعد'
                                                  : (l.hasShortage
                                                      ? 'عجز'
                                                      : (l.hasSurplus
                                                          ? 'زيادة'
                                                          : 'مطابق')));
                                          final pal = hideSys
                                              ? (l.isCounted
                                                  ? colors.emerald
                                                  : colors.amber)
                                              : (!l.isCounted
                                                  ? colors.amber
                                                  : (l.hasShortage
                                                      ? colors.rose
                                                      : (l.hasSurplus
                                                          ? colors.blue
                                                          : colors.emerald)));

                                          return InkWell(
                                            onTap: () => setState(
                                              () => _selectedRowIdx = idx,
                                            ),
                                            splashFactory:
                                                NoSplash.splashFactory,
                                            child: Container(
                                              height: 46,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              color: isFlash
                                                  ? colors.emerald.tintBg
                                                  : (_selectedRowIdx == idx
                                                      ? colors.blue.tintBg
                                                          .withValues(
                                                              alpha: 0.35)
                                                      : null),
                                              child: Row(
                                                children: [
                                                  SizedBox(
                                                    width: 80,
                                                    child: Text(
                                                      l.productCode,
                                                      style: context
                                                          .tabularStyle(
                                                        textTheme.labelSmall
                                                            ?.copyWith(
                                                          color: colors
                                                              .blue.primary,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: Text(
                                                      l.productName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: textTheme.bodySmall
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(
                                                    width: 110,
                                                    child: Text(
                                                      l.barcode.isEmpty
                                                          ? '—'
                                                          : l.barcode,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: context
                                                          .tabularStyle(
                                                        textTheme.labelSmall
                                                            ?.copyWith(
                                                          color:
                                                              colors.textMuted,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(
                                                    width: 68,
                                                    child: Text(
                                                      l.unitName,
                                                      style:
                                                          textTheme.labelSmall,
                                                    ),
                                                  ),
                                                  if (!hideSys)
                                                    SizedBox(
                                                      width: 82,
                                                      child: Text(
                                                        _fmtQty(
                                                          l.systemQtySnapshot,
                                                        ),
                                                        style: context
                                                            .tabularStyle(
                                                          textTheme.bodySmall
                                                              ?.copyWith(
                                                            color: colors
                                                                .textSecondary,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  SizedBox(
                                                    width: 108,
                                                    child: Padding(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 4,
                                                      ),
                                                      child: SizedBox(
                                                        height: 32,
                                                        child: TextField(
                                                          controller:
                                                              _qtyCtrls[l.id],
                                                          focusNode:
                                                              _qtyFocuses[l.id],
                                                          readOnly: _isReadOnly,
                                                          textAlign:
                                                              TextAlign.center,
                                                          keyboardType:
                                                              const TextInputType
                                                                  .numberWithOptions(
                                                            decimal: true,
                                                          ),
                                                          style: context
                                                              .tabularStyle(
                                                            textTheme.bodySmall
                                                                ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                            ),
                                                          ),
                                                          decoration:
                                                              InputDecoration(
                                                            isDense: true,
                                                            hintText: '—',
                                                            filled: true,
                                                            fillColor:
                                                                colors.panel,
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
                                                                      .circular(
                                                                5,
                                                              ),
                                                              borderSide:
                                                                  BorderSide(
                                                                color: colors
                                                                    .borderStrong,
                                                              ),
                                                            ),
                                                            enabledBorder:
                                                                OutlineInputBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                5,
                                                              ),
                                                              borderSide:
                                                                  BorderSide(
                                                                color: colors
                                                                    .borderStrong,
                                                              ),
                                                            ),
                                                          ),
                                                          onChanged: (val) {
                                                            final trimmed =
                                                                val.trim();
                                                            final lineIdx = _lines
                                                                .indexWhere(
                                                              (x) =>
                                                                  x.id == l.id,
                                                            );
                                                            if (lineIdx < 0) {
                                                              return;
                                                            }
                                                            if (trimmed
                                                                .isEmpty) {
                                                              setState(() {
                                                                _lines[lineIdx] =
                                                                    l.copyWith(
                                                                  isCounted:
                                                                      false,
                                                                  countedQty:
                                                                      0.0,
                                                                );
                                                              });
                                                              return;
                                                            }
                                                            final parsed =
                                                                double.tryParse(
                                                              trimmed,
                                                            );
                                                            if (parsed == null) {
                                                              return;
                                                            }
                                                            setState(() {
                                                              _lines[lineIdx] =
                                                                  l.copyWith(
                                                                isCounted: true,
                                                                countedQty:
                                                                    parsed,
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
                                                    width: 96,
                                                    child: Align(
                                                      alignment:
                                                          AlignmentDirectional
                                                              .centerStart,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 7,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: pal.tintBg,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                          border: Border.all(
                                                            color:
                                                                pal.tintBorder,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          statusText,
                                                          style: textTheme
                                                              .labelSmall
                                                              ?.copyWith(
                                                            fontSize: 10.5,
                                                            color: pal.primary,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  if (!hideSys) ...[
                                                    SizedBox(
                                                      width: 82,
                                                      child: Text(
                                                        !l.isCounted
                                                            ? '—'
                                                            : (v > 0
                                                                ? '+${_fmtQty(v)}'
                                                                : _fmtQty(v)),
                                                        style: context
                                                            .tabularStyle(
                                                          textTheme.bodySmall
                                                              ?.copyWith(
                                                            color: pal.primary,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 108,
                                                      child: Text(
                                                        !l.isCounted
                                                            ? '—'
                                                            : '${WatadProduct.formatNumber(l.varianceCostValue)} ج.م',
                                                        style: context
                                                            .tabularStyle(
                                                          textTheme.bodySmall
                                                              ?.copyWith(
                                                            color: pal.primary,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                  if (!_isReadOnly)
                                                    SizedBox(
                                                      width: 44,
                                                      child: IconButton(
                                                        tooltip:
                                                            'حذف (Ctrl+Delete)',
                                                        onPressed: () =>
                                                            _removeLine(l.id),
                                                        icon: Icon(
                                                          Icons.delete_outline,
                                                          size: 16,
                                                          color: colors
                                                              .rose.primary,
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
                ),
              ),
            ),

            // 4. Zone 4: Pinned Bottom Summary Footer
            Container(
              key: const Key('stocktake_editor_bottom_footer'),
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
                        label: 'معدود: $countedCount / ${_lines.length}',
                        palette: colors.blue,
                      ),
                      if (hideSys)
                        AuditTagPill(
                          label: 'وضع الجرد الأعمى نشط',
                          palette: colors.teal,
                        )
                      else ...[
                        AuditTagPill(
                          label:
                              'صافي فرق الكمية: ${netVarQty > 0 ? "+${_fmtQty(netVarQty)}" : _fmtQty(netVarQty)}',
                          palette: netVarQty < 0 ? colors.rose : colors.indigo,
                        ),
                        AuditTagPill(
                          label:
                              'صافي قيمة الفروقات: ${WatadProduct.formatNumber(netVarCost)} ج.م',
                          palette:
                              netVarCost < 0 ? colors.rose : colors.emerald,
                        ),
                      ],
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
                            onPressed: _postSession,
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.emerald.primary,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 15,
                            ),
                            label: const Text('اعتماد وترحيل التسوية (Ctrl+Enter)'),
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
