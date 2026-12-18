import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/providers/units_provider.dart';
import '../../printing/providers/print_providers.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';
import '../engine/promotion_pricing_engine.dart';
import '../models/promotion_models.dart';
import '../providers/promotions_provider.dart';
import '../presentation/widgets/promotion_bulk_import_dialog.dart';

class _PromoUndoSnapshot {
  const _PromoUndoSnapshot({
    required this.name,
    required this.notes,
    required this.startDate,
    required this.endDate,
    required this.isEnabled,
    required this.priority,
    required this.items,
  });

  final String name;
  final String notes;
  final DateTime startDate;
  final DateTime endDate;
  final bool isEnabled;
  final int priority;
  final List<PromotionItem> items;
}

class _PromoRowControllers {
  _PromoRowControllers(PromotionItem item)
      : promoPrice = TextEditingController(
          text: item.promoPrice.toStringAsFixed(2),
        ),
        discountPct = TextEditingController(
          text: item.discountPercent.toStringAsFixed(1),
        ),
        minQty = TextEditingController(text: _fmtQty(item.minQty)),
        maxQty = TextEditingController(text: _fmtQty(item.maxQty)),
        promoFocus = FocusNode(),
        discountFocus = FocusNode(),
        minFocus = FocusNode(),
        maxFocus = FocusNode();

  final TextEditingController promoPrice;
  final TextEditingController discountPct;
  final TextEditingController minQty;
  final TextEditingController maxQty;
  final FocusNode promoFocus;
  final FocusNode discountFocus;
  final FocusNode minFocus;
  final FocusNode maxFocus;

  static String _fmtQty(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  void syncFromItem(PromotionItem item) {
    final pTxt = item.promoPrice.toStringAsFixed(2);
    if (!promoFocus.hasFocus && promoPrice.text != pTxt) {
      promoPrice.text = pTxt;
    }
    final dTxt = item.discountPercent.toStringAsFixed(1);
    if (!discountFocus.hasFocus && discountPct.text != dTxt) {
      discountPct.text = dTxt;
    }
    final minTxt = _fmtQty(item.minQty);
    if (!minFocus.hasFocus && minQty.text != minTxt) {
      minQty.text = minTxt;
    }
    final maxTxt = _fmtQty(item.maxQty);
    if (!maxFocus.hasFocus && maxQty.text != maxTxt) {
      maxQty.text = maxTxt;
    }
  }

  void dispose() {
    promoPrice.dispose();
    discountPct.dispose();
    minQty.dispose();
    maxQty.dispose();
    promoFocus.dispose();
    discountFocus.dispose();
    minFocus.dispose();
    maxFocus.dispose();
  }
}

/// Rapid-entry full-bleed editor for creating and managing Promotional Magazines.
class PromotionEditorScreen extends ConsumerStatefulWidget {
  const PromotionEditorScreen({
    super.key,
    required this.tabId,
    this.campaignId,
  });

  final String tabId;
  final String? campaignId;

  @override
  ConsumerState<PromotionEditorScreen> createState() =>
      _PromotionEditorScreenState();
}

class _PromotionEditorScreenState extends ConsumerState<PromotionEditorScreen> {
  static const int _maxUndo = 30;
  static const String _omniboxTapGroup = 'promo_omnibox_group';

  String? _activeCampaignId;
  String _campaignCode = '';
  bool _isDraft = true;
  bool _isEnabled = true;
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 7));
  DateTime _createdAt = DateTime.now();
  String _createdBy = 'طارق إبراهيم';
  bool _metadataExpanded = true;
  bool _isDirty = false;
  int? _focusedRowIndex;
  String? _validationError;

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _priorityCtrl = TextEditingController(text: '0');
  final TextEditingController _omniboxCtrl = TextEditingController();
  final FocusNode _omniboxFocus = FocusNode();
  final LayerLink _omniboxLayerLink = LayerLink();
  final ScrollController _gridHScroll = ScrollController();
  final ScrollController _gridVScroll = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  List<PromotionItem> _items = [];
  final Map<String, _PromoRowControllers> _rowControllers = {};
  final List<_PromoUndoSnapshot> _undoStack = [];
  final List<_PromoUndoSnapshot> _redoStack = [];

  OverlayEntry? _omniboxOverlay;
  List<WatadProduct> _omniboxSuggestions = const [];
  int _omniboxHighlight = 0;

  ProductFastIndex? _fastIndex;
  List<WatadProduct>? _indexedProducts;

  @override
  void initState() {
    super.initState();
    _hydrateInitialCampaign();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  void _hydrateInitialCampaign() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final actor =
        ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';
    final existing = widget.campaignId == null
        ? null
        : ref.read(promotionsProvider.notifier).byId(widget.campaignId);

    if (existing != null) {
      _activeCampaignId = existing.id;
      _campaignCode = existing.code;
      _isDraft = existing.isDraft;
      _isEnabled = existing.isEnabled;
      _startDate = existing.startDate;
      _endDate = existing.endDate;
      _createdAt = existing.createdAt;
      _createdBy = existing.createdBy;
      _nameCtrl.text = existing.name;
      _notesCtrl.text = existing.notes;
      _priorityCtrl.text = existing.priority.toString();
      _items = List.of(existing.items);
    } else {
      _activeCampaignId = null;
      _campaignCode = '';
      _isDraft = true;
      _isEnabled = true;
      _startDate = today;
      _endDate = DateTime(
        today.year,
        today.month,
        today.day,
        23,
        59,
        59,
      ).add(const Duration(days: 7));
      _createdAt = now;
      _createdBy = actor;
      _nameCtrl.text = '';
      _notesCtrl.text = '';
      _priorityCtrl.text = '0';
      _items = [];
    }

    for (final item in _items) {
      _rowControllers[item.id] = _PromoRowControllers(item);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _removeOmniboxOverlay();
    _toast.dismiss();
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    _priorityCtrl.dispose();
    _omniboxCtrl.dispose();
    _omniboxFocus.dispose();
    _gridHScroll.dispose();
    _gridVScroll.dispose();
    for (final c in _rowControllers.values) {
      c.dispose();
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

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    final isCtrl = HardwareKeyboard.instance.isControlPressed;

    if (key == LogicalKeyboardKey.f2) {
      _omniboxFocus.requestFocus();
      _omniboxCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _omniboxCtrl.text.length,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      _openAdvancedProductSearch();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyS) {
      _saveCampaign(publish: false);
      return true;
    }
    if (isCtrl &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      _saveCampaign(publish: true);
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
      if (_focusedRowIndex != null &&
          _focusedRowIndex! >= 0 &&
          _focusedRowIndex! < _items.length) {
        _deleteItemAt(_focusedRowIndex!);
        return true;
      }
    }
    if (key == LogicalKeyboardKey.escape && _omniboxOverlay != null) {
      _removeOmniboxOverlay();
      return true;
    }
    return false;
  }

  _PromoUndoSnapshot _captureSnapshot() => _PromoUndoSnapshot(
        name: _nameCtrl.text,
        notes: _notesCtrl.text,
        startDate: _startDate,
        endDate: _endDate,
        isEnabled: _isEnabled,
        priority: int.tryParse(_priorityCtrl.text.trim()) ?? 0,
        items: List.of(_items),
      );

  void _pushUndo() {
    _undoStack.add(_captureSnapshot());
    if (_undoStack.length > _maxUndo) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _restoreSnapshot(_PromoUndoSnapshot snap) {
    _nameCtrl.text = snap.name;
    _notesCtrl.text = snap.notes;
    _priorityCtrl.text = snap.priority.toString();

    final keepIds = {for (final i in snap.items) i.id};
    final staleIds = _rowControllers.keys
        .where((id) => !keepIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _rowControllers.remove(id)?.dispose();
    }

    setState(() {
      _startDate = snap.startDate;
      _endDate = snap.endDate;
      _isEnabled = snap.isEnabled;
      _items = List.of(snap.items);
      for (final item in _items) {
        final ctrl = _rowControllers.putIfAbsent(
          item.id,
          () => _PromoRowControllers(item),
        );
        ctrl.syncFromItem(item);
      }
      _isDirty = true;
    });
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_captureSnapshot());
    final snap = _undoStack.removeLast();
    _restoreSnapshot(snap);
    _toast.show(
      context,
      message: 'تم التراجع عن آخر تعديل',
      tone: WatadToastTone.info,
    );
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_captureSnapshot());
    final snap = _redoStack.removeLast();
    _restoreSnapshot(snap);
    _toast.show(
      context,
      message: 'تمت إعادة التعديل',
      tone: WatadToastTone.info,
    );
  }

  PromotionCampaign _buildDraftModel() {
    return PromotionCampaign(
      id: _activeCampaignId ?? '',
      code: _campaignCode,
      name: _nameCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      isDraft: _isDraft,
      isEnabled: _isEnabled,
      priority: int.tryParse(_priorityCtrl.text.trim()) ?? 0,
      items: List.of(_items),
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      createdBy: _createdBy,
    );
  }

  void _addOrMergeProduct(
    WatadProduct product, {
    double? discountPercentOverride,
    double? minQtyOverride,
    double? maxQtyOverride,
    bool recordUndo = true,
  }) {
    final base = product.baseUnit;
    final units = ref.read(unitsProvider);
    var unitName = base.unitId;
    for (final u in units) {
      if (u.id == base.unitId) {
        unitName = u.nameAr;
        break;
      }
    }
    final cost =
        product.lastNetCost > 0 ? product.lastNetCost : product.averageCost;
    final regular = base.salePrice;
    final disc = (discountPercentOverride ?? 10.0).clamp(0.0, 99.0);
    final computedPromo = double.parse(
      (regular * (1.0 - disc / 100.0)).toStringAsFixed(2),
    );
    final barcode = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : null;

    if (recordUndo) _pushUndo();

    final existingIdx = _items.indexWhere((i) => i.productId == product.id);
    if (existingIdx >= 0) {
      final existing = _items[existingIdx];
      final updated = existing.copyWith(
        promoPrice: discountPercentOverride != null
            ? computedPromo
            : existing.promoPrice,
        minQty: minQtyOverride ?? existing.minQty,
        maxQty: maxQtyOverride ?? existing.maxQty,
      );
      setState(() {
        _items[existingIdx] = updated;
        _rowControllers[updated.id]?.syncFromItem(updated);
        _focusedRowIndex = existingIdx;
        _isDirty = true;
        _validationError = null;
      });
      return;
    }

    final id = ref.read(promotionsProvider.notifier).nextItemId();
    final newItem = PromotionItem(
      id: id,
      productId: product.id,
      productCode: product.itemCode,
      productName: product.nameAr,
      barcode: barcode,
      unitName: unitName,
      regularPrice: regular,
      costPrice: cost,
      promoPrice: computedPromo,
      minQty: minQtyOverride ?? 0.0,
      maxQty: maxQtyOverride ?? 0.0,
    );
    final ctrl = _PromoRowControllers(newItem);
    _rowControllers[id] = ctrl;

    setState(() {
      _items = [..._items, newItem];
      _focusedRowIndex = _items.length - 1;
      _isDirty = true;
      _validationError = null;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ctrl.promoFocus.requestFocus();
      ctrl.promoPrice.selection = TextSelection(
        baseOffset: 0,
        extentOffset: ctrl.promoPrice.text.length,
      );
    });
  }

  void _deleteItemAt(int index) {
    if (index < 0 || index >= _items.length) return;
    _pushUndo();
    final target = _items[index];
    setState(() {
      _items.removeAt(index);
      _rowControllers.remove(target.id)?.dispose();
      if (_items.isEmpty) {
        _focusedRowIndex = null;
      } else {
        _focusedRowIndex = math.min(index, _items.length - 1);
      }
      _isDirty = true;
    });
  }

  void _updatePromoPriceAt(int index, String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed < 0) return;
    final item = _items[index];
    final updated = item.copyWith(promoPrice: parsed);
    setState(() {
      _items[index] = updated;
      _isDirty = true;
    });
    final ctrl = _rowControllers[item.id];
    if (ctrl != null && !ctrl.discountFocus.hasFocus) {
      ctrl.discountPct.text = updated.discountPercent.toStringAsFixed(1);
    }
  }

  void _updateDiscountPercentAt(int index, String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed < 0 || parsed >= 100) return;
    final item = _items[index];
    final computed = double.parse(
      (item.regularPrice * (1.0 - parsed / 100.0)).toStringAsFixed(2),
    );
    final updated = item.copyWith(promoPrice: math.max(0.0, computed));
    setState(() {
      _items[index] = updated;
      _isDirty = true;
    });
    final ctrl = _rowControllers[item.id];
    if (ctrl != null && !ctrl.promoFocus.hasFocus) {
      ctrl.promoPrice.text = updated.promoPrice.toStringAsFixed(2);
    }
  }

  void _updateMinQtyAt(int index, String raw) {
    final parsed = double.tryParse(raw.trim()) ?? 0.0;
    setState(() {
      _items[index] = _items[index].copyWith(minQty: math.max(0.0, parsed));
      _isDirty = true;
    });
  }

  void _updateMaxQtyAt(int index, String raw) {
    final parsed = double.tryParse(raw.trim()) ?? 0.0;
    setState(() {
      _items[index] = _items[index].copyWith(maxQty: math.max(0.0, parsed));
      _isDirty = true;
    });
  }

  void _onOmniboxChanged(String q, List<WatadProduct> products) {
    final trimmed = q.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _omniboxSuggestions = const [];
        _omniboxHighlight = 0;
      });
      _removeOmniboxOverlay();
      return;
    }
    final index = _ensureFastIndex(products);
    final exact = index.lookupExact(trimmed);
    final matches = exact != null
        ? <WatadProduct>[exact.product]
        : index.searchByName(trimmed, limit: 8);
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
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    final index = _ensureFastIndex(products);
    final exact = index.lookupExact(trimmed);
    WatadProduct? picked = exact?.product;
    picked ??= _omniboxSuggestions.isNotEmpty
        ? _omniboxSuggestions[_omniboxHighlight.clamp(
            0,
            _omniboxSuggestions.length - 1,
          )]
        : null;

    if (picked == null) {
      _toast.show(
        context,
        message: 'لم يتم العثور على صنف مطابق لـ "$trimmed"',
        tone: WatadToastTone.warning,
      );
      return;
    }

    _omniboxCtrl.clear();
    setState(() => _omniboxSuggestions = const []);
    _removeOmniboxOverlay();
    _addOrMergeProduct(picked);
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
        final safeIdx = _omniboxHighlight.clamp(
          0,
          _omniboxSuggestions.length - 1,
        );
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
                        itemCount: _omniboxSuggestions.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: colors.border),
                        itemBuilder: (_, idx) {
                          final p = _omniboxSuggestions[idx];
                          final highlighted = idx == safeIdx;
                          return InkWell(
                            onTap: () {
                              _omniboxCtrl.clear();
                              setState(() => _omniboxSuggestions = const []);
                              _removeOmniboxOverlay();
                              _addOrMergeProduct(p);
                            },
                            child: Container(
                              color: highlighted ? colors.emerald.tintBg : null,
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
                                      border: Border.all(color: colors.border),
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
                                  Text(
                                    '${WatadProduct.formatNumber(p.baseUnit.salePrice)} ج.م',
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

  Future<void> _openAdvancedProductSearch() async {
    _removeOmniboxOverlay();
    final picked = await showDialog<WatadProduct>(
      context: context,
      builder: (_) => const ProductAdvancedSearchDialog(warehouseId: 'wh_1'),
    );
    if (picked != null && mounted) {
      _addOrMergeProduct(picked);
    }
  }

  Future<void> _openBulkImportDialog() async {
    _removeOmniboxOverlay();
    final result = await showDialog<BulkPromotionImportResult>(
      context: context,
      builder: (_) => PromotionBulkImportDialog(
        existingProductIds: {for (final i in _items) i.productId},
      ),
    );
    if (result != null && result.products.isNotEmpty && mounted) {
      _pushUndo();
      for (final p in result.products) {
        _addOrMergeProduct(
          p,
          discountPercentOverride: result.discountPercent,
          minQtyOverride: result.minQty,
          maxQtyOverride: result.maxQty,
          recordUndo: false,
        );
      }
      _toast.show(
        context,
        message:
            'تم استيراد ${result.products.length} صنف بخصم ${result.discountPercent.toStringAsFixed(0)}%',
        tone: WatadToastTone.success,
      );
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    _pushUndo();
    setState(() {
      if (isStart) {
        _startDate = DateTime(picked.year, picked.month, picked.day);
        if (_endDate.isBefore(_startDate)) {
          _endDate = DateTime(
            picked.year,
            picked.month,
            picked.day,
            23,
            59,
            59,
          );
        }
      } else {
        _endDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          23,
          59,
          59,
        );
      }
      _isDirty = true;
    });
  }

  void _saveCampaign({required bool publish}) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() {
        _validationError = 'يرجى إدخال اسم حملة العروض أو المجلة.';
      });
      return;
    }
    if (_endDate.isBefore(_startDate)) {
      setState(() {
        _validationError =
            'تاريخ النهاية يجب أن يكون مساوياً لتاريخ البداية أو بعده.';
      });
      return;
    }
    if (publish && _items.isEmpty) {
      setState(() {
        _validationError =
            'يجب إضافة صنف واحد على الأقل قبل اعتماد ونشر الحملة.';
      });
      return;
    }
    final draftModel = _buildDraftModel();
    if (publish) {
      final invalidIdx = _items.indexWhere(
        (i) => i.promoPrice <= 0 || i.isPriceNotDiscounted,
      );
      if (invalidIdx >= 0) {
        final bad = _items[invalidIdx];
        final invalidCount = draftModel.notDiscountedCount;
        final msg = bad.promoPrice <= 0
            ? 'لا يمكن اعتماد الحملة: الصنف "${bad.productName}" بسعر عرض غير صالح (0 أو أقل).'
            : 'لا يمكن اعتماد الحملة: سعر العرض لصنف "${bad.productName}" يجب أن يكون أقل من السعر العادي (${WatadProduct.formatNumber(bad.regularPrice)} ج.م) — إجمالي التنبيهات: $invalidCount';
        setState(() {
          _focusedRowIndex = invalidIdx;
          _validationError = msg;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final ctrl = _rowControllers[bad.id];
          ctrl?.promoFocus.requestFocus();
          if (ctrl != null) {
            ctrl.promoPrice.selection = TextSelection(
              baseOffset: 0,
              extentOffset: ctrl.promoPrice.text.length,
            );
          }
        });
        _toast.show(
          context,
          message: msg,
          tone: WatadToastTone.warning,
        );
        return;
      }
    }

    final notifier = ref.read(promotionsProvider.notifier);
    final saved = publish
        ? notifier.publishCampaign(draftModel)
        : notifier.saveDraft(draftModel);

    setState(() {
      _activeCampaignId = saved.id;
      _campaignCode = saved.code;
      _isDraft = saved.isDraft;
      _createdAt = saved.createdAt;
      _createdBy = saved.createdBy;
      _isDirty = false;
      _validationError = null;
    });

    ref.read(workspaceProvider.notifier).updateTabInfo(
          widget.tabId,
          title: saved.name,
          entityId: saved.id,
        );

    _toast.show(
      context,
      message: publish
          ? 'تم اعتماد ونشر حملة العروض ${saved.code} بنجاح'
          : 'تم حفظ مسودة حملة العروض ${saved.code}',
      tone: WatadToastTone.success,
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final allProducts = ref.watch(productsProvider).products;
    final allCampaigns = ref.watch(promotionsProvider);

    final draftModel = _buildDraftModel();
    final status = draftModel.statusAt(DateTime.now());
    final overlaps = PromotionPricingEngine.detectOverlappingProducts(
      draftModel,
      allCampaigns,
    );

    final statusPal = switch (status) {
      PromotionStatus.draft => colors.indigo,
      PromotionStatus.scheduled => colors.blue,
      PromotionStatus.active => colors.emerald,
      PromotionStatus.paused => colors.amber,
      PromotionStatus.expired => colors.rose,
    };

    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Pinned Top Action Header
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: colors.emerald.tintBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.emerald.tintBorder),
                        ),
                        child: Icon(
                          Icons.local_offer_outlined,
                          size: 16,
                          color: colors.emerald.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _campaignCode.isEmpty
                            ? 'مجلة عروض جديدة'
                            : _campaignCode,
                        style: context.tabularStyle(
                          textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusPal.tintBg,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: statusPal.tintBorder),
                        ),
                        child: Text(
                          status.labelAr,
                          style: textTheme.labelSmall?.copyWith(
                            color: statusPal.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_isDirty) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.amber.tintBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: colors.amber.tintBorder),
                          ),
                          child: Text(
                            'غير محفوظ',
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.amber.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'تراجع (Ctrl+Z)',
                        onPressed: _undoStack.isEmpty ? null : _undo,
                        icon: const Icon(Icons.undo_rounded, size: 17),
                      ),
                      IconButton(
                        tooltip: 'إعادة (Ctrl+Y)',
                        onPressed: _redoStack.isEmpty ? null : _redo,
                        icon: const Icon(Icons.redo_rounded, size: 17),
                      ),
                      if (_items.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () {
                            ref
                                .read(printQueueProvider.notifier)
                                .loadFromPromotionCampaign(_buildDraftModel());
                            ref
                                .read(workspaceProvider.notifier)
                                .openPrintStudioTab();
                          },
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: const Text('طباعة تيكت وساينات المجلة'),
                        ),
                      if (_activeCampaignId != null)
                        WatadAuditHistoryButton(
                          module: AuditModule.promotions,
                          entityType: 'promotion_campaign',
                          entityId: _activeCampaignId!,
                          entityCode: _campaignCode,
                          entityTitle: _nameCtrl.text.trim().isEmpty
                              ? _campaignCode
                              : _nameCtrl.text.trim(),
                        ),
                      if (_activeCampaignId != null && _isDraft)
                        OutlinedButton.icon(
                          onPressed: () {
                            final ok = ref
                                .read(promotionsProvider.notifier)
                                .deleteDraft(_activeCampaignId!);
                            if (ok) {
                              ref
                                  .read(workspaceProvider.notifier)
                                  .closeTab(widget.tabId);
                            }
                          },
                          icon: Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: colors.rose.primary,
                          ),
                          label: Text(
                            'حذف المسودة',
                            style: TextStyle(color: colors.rose.primary),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => setState(
                          () => _metadataExpanded = !_metadataExpanded,
                        ),
                        icon: Icon(
                          _metadataExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: 16,
                        ),
                        label: Text(
                          _metadataExpanded ? 'طي البيانات' : 'إظهار البيانات',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_validationError != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: colors.rose.tintBg,
                  border: Border(bottom: BorderSide(color: colors.rose.tintBorder)),
                ),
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
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _validationError = null),
                      icon: const Icon(Icons.close, size: 15),
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),

            // 2. Collapsible Header Metadata Card
            if (_metadataExpanded)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: LayoutBuilder(
                  builder: (_, cons) {
                    final narrow = cons.maxWidth < 920;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SizedBox(
                          width: narrow ? cons.maxWidth : 300,
                          child: WatadTextField(
                            label: 'اسم الحملة / المجلة',
                            isRequired: true,
                            controller: _nameCtrl,
                            hintText: 'مثال: مجلة عروض رمضان 2026',
                            onChanged: (_) => setState(() => _isDirty = true),
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: WatadLabeledField(
                            label: 'تاريخ البداية',
                            isRequired: true,
                            child: InkWell(
                              onTap: () => _pickDate(isStart: true),
                              child: Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(
                                    spacing.borderRadius,
                                  ),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today_outlined,
                                      size: 14,
                                      color: colors.textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _fmtDate(_startDate),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.tabularStyle(
                                          textTheme.bodySmall?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 170,
                          child: WatadLabeledField(
                            label: 'تاريخ النهاية',
                            isRequired: true,
                            child: InkWell(
                              onTap: () => _pickDate(isStart: false),
                              child: Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(
                                    spacing.borderRadius,
                                  ),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.event_outlined,
                                      size: 14,
                                      color: colors.textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _fmtDate(_endDate),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.tabularStyle(
                                          textTheme.bodySmall?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: WatadTextField(
                            label: 'الأولوية',
                            controller: _priorityCtrl,
                            hintText: '0',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            textStyle: context.tabularStyle(textTheme.bodySmall),
                            onChanged: (_) => setState(() => _isDirty = true),
                          ),
                        ),
                        SizedBox(
                          width: narrow ? cons.maxWidth : 240,
                          child: WatadTextField(
                            label: 'ملاحظات داخلية',
                            controller: _notesCtrl,
                            hintText: 'وصف موجز للمجلة أو الفئة المستهدفة...',
                            onChanged: (_) => setState(() => _isDirty = true),
                          ),
                        ),
                        Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(
                              spacing.borderRadius,
                            ),
                            border: Border.all(color: colors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'مفعّلة',
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Transform.scale(
                                scale: 0.82,
                                child: Switch(
                                  value: _isEnabled,
                                  onChanged: (v) {
                                    _pushUndo();
                                    setState(() {
                                      _isEnabled = v;
                                      _isDirty = true;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

            // 3. Fast Entry Bar (F2 Omnibox + F3 Advanced Search + Bulk Import)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TapRegion(
                    groupId: _omniboxTapGroup,
                    child: CompositedTransformTarget(
                      link: _omniboxLayerLink,
                      child: SizedBox(
                        width: 360,
                        height: 38,
                        child: WatadTextField(
                          controller: _omniboxCtrl,
                          focusNode: _omniboxFocus,
                          hintText:
                              'F2: امسح الباركود أو اكتب كود/اسم الصنف للإضافة...',
                          prefixIcon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 17,
                          ),
                          onChanged: (v) => _onOmniboxChanged(v, allProducts),
                          onSubmitted: (v) => _submitOmnibox(v, allProducts),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: _openAdvancedProductSearch,
                      icon: const Icon(Icons.search_rounded, size: 16),
                      label: const Text('بحث متقدم (F3)'),
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: _openBulkImportDialog,
                      icon: const Icon(Icons.library_add_outlined, size: 16),
                      label: const Text('استيراد مجمع حسب التصنيف / المورد'),
                    ),
                  ),
                ],
              ),
            ),

            // 4. Expanded Editable Data Grid (MANDATORY Expanded)
            Expanded(
              child: _items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: colors.emerald.tintBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: colors.emerald.tintBorder,
                                ),
                              ),
                              child: Icon(
                                Icons.local_offer_outlined,
                                size: 26,
                                color: colors.emerald.primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'لم يتم إضافة أصناف بعد داخل مجلة العروض',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'استخدم شريط الإدخال السريع (F2) أو البحث المتقدم (F3) أو الاستيراد المجمع بالتصنيف',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border.all(color: colors.border),
                          borderRadius: BorderRadius.circular(
                            spacing.borderRadius,
                          ),
                        ),
                        child: LayoutBuilder(
                          builder: (_, cons) {
                            final tableW =
                                cons.maxWidth > 1180 ? cons.maxWidth : 1180.0;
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
                                      // Table Header
                                      Container(
                                        height: 36,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.panel,
                                          border: Border(
                                            bottom: BorderSide(
                                              color: colors.border,
                                            ),
                                          ),
                                        ),
                                        child: const Row(
                                          children: [
                                            SizedBox(
                                              width: 30,
                                              child: _EditorColHeader('#'),
                                            ),
                                            SizedBox(width: 8),
                                            Expanded(
                                              flex: 3,
                                              child: _EditorColHeader(
                                                'الصنف والكود والوحدة',
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 92,
                                              child: _EditorColHeader(
                                                'السعر العادي',
                                                align: TextAlign.end,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 84,
                                              child: _EditorColHeader(
                                                'التكلفة',
                                                align: TextAlign.end,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 108,
                                              child: _EditorColHeader(
                                                'سعر العرض',
                                                align: TextAlign.center,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 86,
                                              child: _EditorColHeader(
                                                'الخصم %',
                                                align: TextAlign.center,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 132,
                                              child: _EditorColHeader(
                                                'الربح / الهامش',
                                                align: TextAlign.end,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 82,
                                              child: _EditorColHeader(
                                                'أقل كمية',
                                                align: TextAlign.center,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 82,
                                              child: _EditorColHeader(
                                                'أقصى كمية',
                                                align: TextAlign.center,
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            SizedBox(
                                              width: 44,
                                              child: _EditorColHeader(
                                                'حذف',
                                                align: TextAlign.center,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Virtualized Lines List
                                      Expanded(
                                        child: RepaintBoundary(
                                          child: ListView.separated(
                                            controller: _gridVScroll,
                                            itemCount: _items.length,
                                            separatorBuilder: (_, _) =>
                                                Divider(
                                              height: 1,
                                              color: colors.border,
                                            ),
                                            itemBuilder: (_, idx) {
                                              final item = _items[idx];
                                              final ctrl = _rowControllers
                                                  .putIfAbsent(
                                                item.id,
                                                () =>
                                                    _PromoRowControllers(item),
                                              );
                                              final itemOverlaps =
                                                  overlaps[item.productId] ??
                                                      const [];
                                              return _buildLineRow(
                                                index: idx,
                                                item: item,
                                                ctrl: ctrl,
                                                overlaps: itemOverlaps,
                                                colors: colors,
                                                textTheme: textTheme,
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
                    ),
            ),

            // 5. Pinned Bottom Summary Footer Bar (100% full width, flush bottom)
            _buildBottomFooter(
              context,
              draftModel: draftModel,
              colors: colors,
              textTheme: textTheme,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLineRow({
    required int index,
    required PromotionItem item,
    required _PromoRowControllers ctrl,
    required List<OverlappingPromotionConflict> overlaps,
    required WatadColors colors,
    required TextTheme textTheme,
  }) {
    final isFocused = _focusedRowIndex == index;
    final isNotDiscounted = item.promoPrice <= 0 || item.isPriceNotDiscounted;
    final profitPal = (isNotDiscounted || item.isBelowCost)
        ? colors.rose
        : (item.isLowMargin ? colors.amber : colors.emerald);

    final rowBg = (isNotDiscounted || item.isBelowCost)
        ? colors.rose.tintBg
        : (isFocused ? colors.accentSubtle : colors.surface);

    return GestureDetector(
      onTap: () => setState(() => _focusedRowIndex = index),
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: rowBg,
          border: BorderDirectional(
            start: BorderSide(
              color: (isNotDiscounted || item.isBelowCost)
                  ? colors.rose.primary
                  : (overlaps.isNotEmpty
                      ? colors.amber.primary
                      : (isFocused ? colors.accent : Colors.transparent)),
              width: 3,
            ),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                '${index + 1}',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                          '${item.productCode} • ${item.unitName}',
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
                  if (isNotDiscounted) ...[
                    Tooltip(
                      message:
                          'يجب أن يكون سعر العرض أقل من السعر العادي (${WatadProduct.formatNumber(item.regularPrice)} ج.م)',
                      child: Container(
                        margin: const EdgeInsetsDirectional.only(end: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.rose.tintBg,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: colors.rose.tintBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 13,
                              color: colors.rose.primary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              item.promoPrice <= 0 ? 'سعر غير صالح' : 'أعلى من العادي',
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: colors.rose.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (overlaps.isNotEmpty)
                    Tooltip(
                      message:
                          'تداخل زمني مع: ${overlaps.map((o) => "${o.conflictingCampaignName} (${WatadProduct.formatNumber(o.conflictingPromoPrice)} ج.م)").join(" • ")}',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.amber.tintBg,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: colors.amber.tintBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 13,
                              color: colors.amber.primary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'تداخل (${overlaps.length})',
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: colors.amber.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 92,
              child: Text(
                '${WatadProduct.formatNumber(item.regularPrice)} ج.م',
                textAlign: TextAlign.end,
                style: context.tabularStyle(
                  textTheme.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 84,
              child: Text(
                WatadProduct.formatNumber(item.costPrice),
                textAlign: TextAlign.end,
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 108,
              height: 34,
              child: _GridNumericInput(
                controller: ctrl.promoPrice,
                focusNode: ctrl.promoFocus,
                accentBorder: (isNotDiscounted || item.isBelowCost)
                    ? colors.rose.primary
                    : colors.emerald.primary,
                onFocus: () => setState(() => _focusedRowIndex = index),
                onChanged: (v) => _updatePromoPriceAt(index, v),
                onSubmitted: () => ctrl.discountFocus.requestFocus(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 86,
              height: 34,
              child: isNotDiscounted
                  ? Tooltip(
                      message:
                          'يجب أن يكون سعر العرض أقل من السعر العادي (${WatadProduct.formatNumber(item.regularPrice)} ج.م)',
                      child: _GridNumericInput(
                        controller: ctrl.discountPct,
                        focusNode: ctrl.discountFocus,
                        accentBorder: colors.rose.primary,
                        onFocus: () => setState(() => _focusedRowIndex = index),
                        onChanged: (v) => _updateDiscountPercentAt(index, v),
                        onSubmitted: () => ctrl.minFocus.requestFocus(),
                      ),
                    )
                  : _GridNumericInput(
                      controller: ctrl.discountPct,
                      focusNode: ctrl.discountFocus,
                      onFocus: () => setState(() => _focusedRowIndex = index),
                      onChanged: (v) => _updateDiscountPercentAt(index, v),
                      onSubmitted: () => ctrl.minFocus.requestFocus(),
                    ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 132,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${WatadProduct.formatNumber(item.profitAmount)} ج.م',
                    style: context.tabularStyle(
                      textTheme.bodySmall?.copyWith(
                        color: profitPal.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    item.isBelowCost
                        ? 'خسارة (${item.profitMarginPercent.toStringAsFixed(1)}%)'
                        : 'هامش ${item.profitMarginPercent.toStringAsFixed(1)}%',
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: profitPal.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 82,
              height: 34,
              child: _GridNumericInput(
                controller: ctrl.minQty,
                focusNode: ctrl.minFocus,
                onFocus: () => setState(() => _focusedRowIndex = index),
                onChanged: (v) => _updateMinQtyAt(index, v),
                onSubmitted: () => ctrl.maxFocus.requestFocus(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 82,
              height: 34,
              child: _GridNumericInput(
                controller: ctrl.maxQty,
                focusNode: ctrl.maxFocus,
                onFocus: () => setState(() => _focusedRowIndex = index),
                onChanged: (v) => _updateMaxQtyAt(index, v),
                onSubmitted: () {
                  if (index + 1 < _items.length) {
                    final nextItem = _items[index + 1];
                    _rowControllers[nextItem.id]?.promoFocus.requestFocus();
                  } else {
                    _omniboxFocus.requestFocus();
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 44,
              child: IconButton(
                tooltip: 'حذف الصنف (Ctrl+Delete)',
                onPressed: () => _deleteItemAt(index),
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
  }

  Widget _buildBottomFooter(
    BuildContext context, {
    required PromotionCampaign draftModel,
    required WatadColors colors,
    required TextTheme textTheme,
  }) {
    final belowCount = draftModel.belowCostCount;
    final notDiscountedCount = draftModel.notDiscountedCount;
    final avgDisc = draftModel.averageDiscountPercent;

    return Container(
      key: const Key('promotion_editor_bottom_footer'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderStrong, width: 1)),
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          final showShortcuts = cons.maxWidth >= 1220;
          return Row(
            children: [
              // Start Group: Stats & Warnings
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _FooterStatBadge(
                      label: 'عدد الأصناف',
                      value: '${_items.length}',
                      palette: colors.blue,
                    ),
                    _FooterStatBadge(
                      label: 'متوسط الخصم',
                      value: '${avgDisc.toStringAsFixed(1)}%',
                      palette: colors.emerald,
                    ),
                    if (belowCount > 0)
                      _FooterStatBadge(
                        label: 'تنبيه أقل من التكلفة',
                        value: '$belowCount صنف',
                        palette: colors.rose,
                      ),
                    if (notDiscountedCount > 0)
                      _FooterStatBadge(
                        label: 'تنبيه سعر غير مخفض',
                        value: '$notDiscountedCount صنف',
                        palette: colors.rose,
                      ),
                    if (showShortcuts)
                      Text(
                        'F2 إضافة صنف  •  F3 بحث متقدم  •  Ctrl+S مسودة  •  Ctrl+Enter نشر',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // End Group: Actions
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  SizedBox(
                    height: 36,
                    child: OutlinedButton.icon(
                      onPressed: () => _saveCampaign(publish: false),
                      icon: const Icon(Icons.save_outlined, size: 16),
                      label: const Text('حفظ كمسودة'),
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      onPressed: () => _saveCampaign(publish: true),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.emerald.primary,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.campaign_rounded, size: 16),
                      label: const Text('اعتماد ونشر الحملة'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EditorColHeader extends StatelessWidget {
  const _EditorColHeader(this.label, {this.align = TextAlign.start});

  final String label;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Text(
      label,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _GridNumericInput extends StatelessWidget {
  const _GridNumericInput({
    required this.controller,
    required this.focusNode,
    required this.onFocus,
    required this.onChanged,
    required this.onSubmitted,
    this.accentBorder,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onFocus;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final Color? accentBorder;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textAlign: TextAlign.center,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
      onTap: () {
        onFocus();
        controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: controller.text.length,
        );
      },
      onChanged: onChanged,
      onSubmitted: (_) => onSubmitted(),
      style: context.tabularStyle(
        Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: colors.canvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: accentBorder ?? colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(
            color: accentBorder ?? colors.accent,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}

class _FooterStatBadge extends StatelessWidget {
  const _FooterStatBadge({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
