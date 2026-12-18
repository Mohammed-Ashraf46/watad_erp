import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../inventory_ops/models/inventory_ops_models.dart';
import '../../inventory_ops/models/stocktake_models.dart';
import '../../inventory_ops/presentation/widgets/stocktake_quick_peek_drawer.dart';
import '../../inventory_ops/presentation/widgets/warehouse_transfer_quick_peek_drawer.dart';
import '../../inventory_ops/presentation/widgets/waste_adjustment_quick_peek_drawer.dart';
import '../../inventory_ops/providers/inventory_ops_providers.dart';
import '../../inventory_ops/providers/stocktakes_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../pos/models/pos_models.dart';
import '../../pos/presentation/widgets/pos_receipt_quick_peek_drawer.dart';
import '../../pos/presentation/widgets/pos_thermal_receipt_dialog.dart';
import '../../pos/providers/pos_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/models/purchase_return_models.dart';
import '../../purchasing/presentation/widgets/goods_receipt_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import '../../purchasing/presentation/widgets/purchase_invoice_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/purchase_return_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../purchasing/providers/purchase_returns_provider.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';
import '../engine/stock_ledger_engine.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/item_movement_report_provider.dart';
import '../providers/report_presets_provider.dart';

/// Unified Chronological Stock Movement Ledger & Item Movement Card (`كارت الصنف`).
class ItemMovementCardScreen extends ConsumerStatefulWidget {
  const ItemMovementCardScreen({super.key});

  @override
  ConsumerState<ItemMovementCardScreen> createState() =>
      _ItemMovementCardScreenState();
}

class _ItemMovementCardScreenState
    extends ConsumerState<ItemMovementCardScreen> {
  static const Object _productTapGroup = Object();

  final TextEditingController _productCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _productFocus = FocusNode();
  final LayerLink _productLayerLink = LayerLink();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  OverlayEntry? _productOverlay;
  List<WatadProduct> _suggestions = const [];
  int _highlightIndex = 0;

  ProductFastIndex? _cachedIndex;
  List<WatadProduct>? _indexedProducts;

  bool _filtersExpanded = true;
  bool _modalOpen = false;
  StockMovementEntry? _peekEntry;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(itemMovementReportProvider).searchQuery;
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _removeProductOverlay();
    _toast.dismiss();
    _productCtrl.dispose();
    _searchCtrl.dispose();
    _productFocus.dispose();
    super.dispose();
  }

  ProductFastIndex _ensureFastIndex(List<WatadProduct> products) {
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

    if (isCtrl && key == LogicalKeyboardKey.keyP) {
      _openPdfPreview();
      return true;
    }
    if (key == LogicalKeyboardKey.f2) {
      _productFocus.requestFocus();
      _productCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _productCtrl.text.length,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      _openAdvancedProductSearch();
      return true;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_productOverlay != null) {
        _removeProductOverlay();
        return true;
      }
      if (_peekEntry != null) {
        setState(() => _peekEntry = null);
        return true;
      }
    }
    return false;
  }

  String _fmtQty(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  void _selectProduct(WatadProduct p) {
    _removeProductOverlay();
    _productCtrl.clear();
    setState(() {
      _suggestions = const [];
      _peekEntry = null;
    });
    ref.read(selectedItemMovementProductIdProvider.notifier).select(p.id);
    ref.read(itemMovementReportProvider.notifier).setProductId(p.id);
    _toast.show(
      context,
      message: 'تم عرض كارت حركة "${p.nameAr}" (${p.itemCode})',
      tone: WatadToastTone.info,
    );
  }

  List<WatadProduct> _findProductSuggestions(
    String rawQuery,
    List<WatadProduct> products,
  ) {
    final q = rawQuery.trim().toLowerCase();
    if (q.length < 2) return const [];
    final index = _ensureFastIndex(products);
    final exact = index.lookupExact(q);
    if (exact != null) return [exact.product];

    if (RegExp(r'^\d+$').hasMatch(q)) {
      final matches = <WatadProduct>[];
      for (final p in products) {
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

  void _onProductQueryChanged(String q, List<WatadProduct> products) {
    final matches = _findProductSuggestions(q, products);
    setState(() {
      _suggestions = matches;
      _highlightIndex = 0;
    });
    if (matches.isNotEmpty) {
      _showProductOverlay();
    } else {
      _removeProductOverlay();
    }
  }

  void _submitProductQuery(String q, List<WatadProduct> products) {
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    final index = _ensureFastIndex(products);
    final exact = index.lookupExact(trimmed);
    WatadProduct? picked = exact?.product;
    if (picked == null && _suggestions.isNotEmpty) {
      picked = _suggestions[_highlightIndex.clamp(0, _suggestions.length - 1)];
    }
    if (picked == null) {
      _toast.show(
        context,
        message: 'لم يتم العثور على صنف مطابق لـ "$trimmed"',
        tone: WatadToastTone.warning,
      );
      return;
    }
    _selectProduct(picked);
  }

  void _removeProductOverlay() {
    _productOverlay?.remove();
    _productOverlay = null;
  }

  void _showProductOverlay() {
    if (!mounted) return;
    if (_productOverlay != null) {
      _productOverlay!.markNeedsBuild();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _productOverlay = OverlayEntry(
      builder: (_) {
        if (!mounted || _suggestions.isEmpty) return const SizedBox.shrink();
        final colors = context.watadColors;
        final textTheme = Theme.of(context).textTheme;
        final safeIdx = _highlightIndex.clamp(0, _suggestions.length - 1);

        return Positioned.fill(
          child: CompositedTransformFollower(
            link: _productLayerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 4),
            child: Align(
              alignment: Alignment.topRight,
              child: TapRegion(
                groupId: _productTapGroup,
                onTapOutside: (_) => _removeProductOverlay(),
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
                        itemBuilder: (_, idx) {
                          final p = _suggestions[idx];
                          final highlighted = idx == safeIdx;
                          return Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (_) => _selectProduct(p),
                            child: InkWell(
                              onTap: () => _selectProduct(p),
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
                                        border: Border.all(color: colors.border),
                                      ),
                                      child: Text(
                                        p.itemCode,
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.indigo.primary,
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
                                    const SizedBox(width: 8),
                                    Text(
                                      'رصيد: ${_fmtQty(p.totalStock)}',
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
    overlay.insert(_productOverlay!);
  }

  Future<void> _openAdvancedProductSearch() async {
    _removeProductOverlay();
    final state = ref.read(itemMovementReportProvider);
    final warehouses = ref.read(warehousesProvider);
    final whId = state.warehouseId ??
        (warehouses.isNotEmpty ? warehouses.first.id : 'wh_1');

    _modalOpen = true;
    final picked = await showDialog<WatadProduct>(
      context: context,
      builder: (_) => ProductAdvancedSearchDialog(warehouseId: whId),
    );
    _modalOpen = false;
    if (picked != null && mounted) {
      _selectProduct(picked);
    }
  }

  Map<String, String> _buildFiltersSummary(
    ItemMovementReportState state,
    WatadProduct? product,
    List<dynamic> warehouses,
  ) {
    final map = <String, String>{};
    if (product != null) {
      map['الصنف'] = '${product.itemCode} — ${product.nameAr}';
    }
    if (state.startDate != null) {
      map['من تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.startDate!);
    }
    if (state.endDate != null) {
      map['إلى تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.endDate!);
    }
    if (state.warehouseId != null) {
      for (final w in warehouses) {
        if (w.id == state.warehouseId) {
          map['المخزن'] = w.name;
          break;
        }
      }
    }
    if (state.typeFilter != null) {
      map['نوع الحركة'] = state.typeFilter!.labelAr;
    }
    if (state.directionFilter != ItemMovementDirectionFilter.all) {
      map['الاتجاه'] = state.directionFilter.labelAr;
    }
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(itemMovementReportProvider);
    final notifier = ref.read(itemMovementReportProvider.notifier);
    _modalOpen = true;
    final selected =
        await WatadReportColumnChooserDialog.show<StockMovementEntry>(
      context,
      allColumns: itemMovementColumns,
      selectedColumnIds: state.visibleColumnIds,
      defaultColumnIds: ReportPresetsNotifier.builtInItemMovementPresets
          .firstWhere((p) => p.id == 'preset_im_detailed')
          .visibleColumnIds,
      essentialColumnIds: const [
        'timestamp',
        'type',
        'docCode',
        'qtyIn',
        'qtyOut',
        'balanceAfter',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kItemMovementReportId,
              name: saved.name,
              visibleColumnIds: saved.columnIds,
              sortColumnId: state.sortColumnId,
              sortAscending: state.sortAscending,
            );
        notifier.applyPreset(created);
      },
    );
    _modalOpen = false;
    if (selected != null && mounted) {
      notifier.setVisibleColumns(selected);
    }
  }

  Future<void> _openSavePresetDialog() async {
    _modalOpen = true;
    final name = await showWatadReportSavePresetDialog(context);
    _modalOpen = false;
    if (name == null || name.trim().isEmpty || !mounted) return;
    final state = ref.read(itemMovementReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kItemMovementReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(itemMovementReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(itemMovementReportProvider);
    final product = ref.read(itemMovementSelectedProductProvider);
    final result = ref.read(itemMovementReportResultProvider);
    final warehouses = ref.read(warehousesProvider);

    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<StockMovementEntry>(
      context,
      reportTitle: product == null
          ? 'كارت حركة الصنف'
          : 'كارت حركة الصنف — ${product.nameAr}',
      storeName: 'مول البركة',
      activeFiltersSummary: _buildFiltersSummary(state, product, warehouses),
      visibleColumns: state.visibleColumns,
      result: result,
      entityCode: product == null ? 'ITEM-LEDGER' : 'LEDGER-${product.itemCode}',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(itemMovementReportProvider);
    final product = ref.read(itemMovementSelectedProductProvider);
    final result = ref.read(itemMovementReportResultProvider);
    final warehouses = ref.read(warehousesProvider);

    await exportWatadReportExcel<StockMovementEntry>(
      context: context,
      ref: ref,
      toast: _toast,
      reportTitle: product == null
          ? 'كارت حركة الصنف'
          : 'كارت حركة الصنف — ${product.nameAr}',
      sheetName: 'حركة الصنف',
      filePrefix: product == null
          ? 'Watad_Item_Movement'
          : 'Watad_Ledger_${product.itemCode}',
      entityCode: product == null ? 'ITEM-LEDGER' : 'LEDGER-${product.itemCode}',
      activeFiltersSummary: _buildFiltersSummary(state, product, warehouses),
      visibleColumns: state.visibleColumns,
      result: result,
    );
  }

  Widget? _buildQuickPeekDrawer() {
    final target = _peekEntry;
    if (target == null) return null;

    final workspace = ref.read(workspaceProvider.notifier);
    final blindMode =
        ref.watch(purchasingControlSettingsProvider).blindReceivingMode;

    switch (target.sourceKind) {
      case StockMovementSourceKind.grn:
        final grn = ref
            .watch(goodsReceiptsProvider)
            .cast<GoodsReceiptNote?>()
            .firstWhere((g) => g?.id == target.docId, orElse: () => null);
        if (grn == null) return null;
        return GoodsReceiptQuickPeekDrawer(
          grn: grn,
          blindReceivingMode: blindMode,
          onClose: () => setState(() => _peekEntry = null),
          onEdit: () {
            setState(() => _peekEntry = null);
            workspace.openGoodsReceiptEditorTab(
              grnId: grn.id,
              titleOverride: 'تعديل ${grn.code}',
            );
          },
          onConvertToInvoice: () {
            setState(() => _peekEntry = null);
            workspace.openPurchaseInvoiceEditorTab(
              sourceGrnId: grn.id,
              titleOverride: 'فاتورة من ${grn.code}',
            );
          },
          onCancelGrn: () {
            ref
                .read(goodsReceiptsProvider.notifier)
                .cancelGrn(grn.id, 'إلغاء من كارت حركة الصنف');
            setState(() => _peekEntry = null);
          },
          onOpenPurchaseOrder: (poId) {
            setState(() => _peekEntry = null);
            workspace.openPurchaseOrderEditorTab(orderId: poId);
          },
          onOpenPurchaseInvoice: (invId) {
            setState(() => _peekEntry = null);
            workspace.openPurchaseInvoiceEditorTab(invoiceId: invId);
          },
        );
      case StockMovementSourceKind.purchaseInvoice:
        final inv = ref
            .watch(purchaseInvoicesProvider)
            .cast<PurchaseInvoice?>()
            .firstWhere((i) => i?.id == target.docId, orElse: () => null);
        if (inv == null) return null;
        return PurchaseInvoiceQuickPeekDrawer(
          invoice: inv,
          onClose: () => setState(() => _peekEntry = null),
          onEdit: () {
            setState(() => _peekEntry = null);
            workspace.openPurchaseInvoiceEditorTab(
              invoiceId: inv.id,
              titleOverride: 'تعديل ${inv.code}',
            );
          },
          onRecordPayment: () {
            setState(() => _peekEntry = null);
            workspace.openPurchaseInvoiceEditorTab(
              invoiceId: inv.id,
              titleOverride: 'سداد ${inv.code}',
            );
          },
          onCancelInvoice: () {
            ref
                .read(purchaseInvoicesProvider.notifier)
                .cancelInvoice(inv.id, 'إلغاء من كارت حركة الصنف');
            setState(() => _peekEntry = null);
          },
          onOpenPurchaseOrder: (poId) {
            setState(() => _peekEntry = null);
            workspace.openPurchaseOrderEditorTab(orderId: poId);
          },
        );
      case StockMovementSourceKind.purchaseReturn:
        final ret = ref
            .watch(purchaseReturnsProvider)
            .cast<PurchaseReturn?>()
            .firstWhere((r) => r?.id == target.docId, orElse: () => null);
        if (ret == null) return null;
        return PurchaseReturnQuickPeekDrawer(
          purchaseReturn: ret,
          onClose: () => setState(() => _peekEntry = null),
          onEdit: () {
            setState(() => _peekEntry = null);
            workspace.openPurchaseReturnEditorTab(
              returnId: ret.id,
              titleOverride: 'مرتجع ${ret.code}',
            );
          },
          onCancelReturn: () {
            ref
                .read(purchaseReturnsProvider.notifier)
                .cancelReturn(ret.id, 'إلغاء من كارت حركة الصنف');
            setState(() => _peekEntry = null);
          },
          onOpenSourceInvoice: (invId) {
            setState(() => _peekEntry = null);
            workspace.openPurchaseInvoiceEditorTab(invoiceId: invId);
          },
        );
      case StockMovementSourceKind.posTransaction:
        final tx = ref
            .watch(posTransactionsProvider)
            .cast<PosTransaction?>()
            .firstWhere((t) => t?.id == target.docId, orElse: () => null);
        if (tx == null) return null;
        final shifts = ref.watch(posShiftsProvider);
        String? shiftCode;
        for (final s in shifts) {
          if (s.id == tx.shiftId) {
            shiftCode = s.code;
            break;
          }
        }
        return PosReceiptQuickPeekDrawer(
          transaction: tx,
          shiftCode: shiftCode,
          onClose: () => setState(() => _peekEntry = null),
          onPreview80mm: () => PosThermalReceiptDialog.show(
            context,
            transaction: tx,
            shiftCode: shiftCode,
          ),
        );
      case StockMovementSourceKind.warehouseTransfer:
        final trn = ref
            .watch(warehouseTransfersProvider)
            .cast<WarehouseTransfer?>()
            .firstWhere((t) => t?.id == target.docId, orElse: () => null);
        if (trn == null) return null;
        return WarehouseTransferQuickPeekDrawer(
          transfer: trn,
          onClose: () => setState(() => _peekEntry = null),
          onEditDraft: () {
            setState(() => _peekEntry = null);
            workspace.openWarehouseTransferEditorTab(
              transferId: trn.id,
              titleOverride: 'تحويل ${trn.code}',
            );
          },
        );
      case StockMovementSourceKind.wasteAdjustment:
        final wst = ref
            .watch(wasteAdjustmentsProvider)
            .cast<WasteAdjustment?>()
            .firstWhere((w) => w?.id == target.docId, orElse: () => null);
        if (wst == null) return null;
        return WasteAdjustmentQuickPeekDrawer(
          adjustment: wst,
          onClose: () => setState(() => _peekEntry = null),
          onEditDraft: () {
            setState(() => _peekEntry = null);
            workspace.openWasteAdjustmentEditorTab(
              adjustmentId: wst.id,
              titleOverride: 'هالك ${wst.code}',
            );
          },
        );
      case StockMovementSourceKind.stocktake:
        final stk = ref
            .watch(stocktakesProvider)
            .cast<StocktakeSession?>()
            .firstWhere((s) => s?.id == target.docId, orElse: () => null);
        if (stk == null) return null;
        return StocktakeQuickPeekDrawer(
          session: stk,
          onClose: () => setState(() => _peekEntry = null),
          onOpenEditor: () {
            setState(() => _peekEntry = null);
            workspace.openStocktakeEditorTab(
              sessionId: stk.id,
              titleOverride: 'جرد ${stk.code}',
            );
          },
        );
      case StockMovementSourceKind.adjustment:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(itemMovementReportProvider);
    final notifier = ref.read(itemMovementReportProvider.notifier);
    final products = ref.watch(productsProvider).products;
    final warehouses = ref.watch(warehousesProvider);
    final selectedProduct = ref.watch(itemMovementSelectedProductProvider);
    final card = ref.watch(itemMovementCardResultProvider);
    final result = ref.watch(itemMovementReportResultProvider);
    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kItemMovementReportId)
        .toList(growable: false);

    final visibleCols = state.visibleColumns;
    final opening = card?.openingBalance ?? 0.0;
    final totalIn = card?.totalIn ?? 0.0;
    final totalOut = card?.totalOut ?? 0.0;
    final closing = card?.closingBalance ?? 0.0;
    final closingVal = card?.closingCostValue ?? 0.0;
    final netChange = card?.netChange ?? 0.0;

    final drawer = _buildQuickPeekDrawer();
    final isPosDrawer = _peekEntry?.sourceKind == StockMovementSourceKind.posTransaction;

    return Stack(
      children: [
        SizedBox.expand(
          child: Material(
            color: colors.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Compact Header with Inline Presets
                WatadReportHeaderBar(
                  title: 'كارت الصنف وحركة المخزون',
                  icon: Icons.timeline_outlined,
                  accentPalette: colors.blue,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: itemMovementColumns.length,
                  filtersExpanded: _filtersExpanded,
                  activeFilterCount: state.activeFilterCount,
                  onToggleFilters: () =>
                      setState(() => _filtersExpanded = !_filtersExpanded),
                  onSavePreset: _openSavePresetDialog,
                  inlineCenterStrip: WatadReportInlinePresetsStrip(
                    presets: presets,
                    activePresetId: state.activePresetId,
                    onApplyPreset: notifier.applyPreset,
                    onDeleteCustomPreset: (id) => ref
                        .read(reportPresetsProvider.notifier)
                        .deleteCustomPreset(id),
                  ),
                ),

                // 2. Slim Responsive KPI Strip (Opening / In / Out / Closing / Cost Value)
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'رصيد أول المدة',
                      value: _fmtQty(opening),
                      palette: colors.blue,
                      icon: Icons.first_page_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'إجمالي الوارد (+)',
                      value: '+${_fmtQty(totalIn)}',
                      palette: colors.emerald,
                      icon: Icons.arrow_downward_rounded,
                    ),
                    WatadReportKpiItem(
                      label: 'إجمالي المنصرف (-)',
                      value: '-${_fmtQty(totalOut)}',
                      palette: colors.rose,
                      icon: Icons.arrow_upward_rounded,
                    ),
                    WatadReportKpiItem(
                      label: 'الرصيد النهائي',
                      value: _fmtQty(closing),
                      palette: closing < 0 ? colors.rose : colors.indigo,
                      icon: Icons.inventory_2_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'قيمة الرصيد بالتكلفة',
                      value: '${WatadProduct.formatNumber(closingVal)} ج.م',
                      palette: colors.teal,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ],
                ),

                // 3. Compact 36px-Aligned Filter Bar (F2/F3 Picker + Date Range + Dropdowns)
                if (_filtersExpanded)
                  WatadReportFilterBar(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        // Active Product Badge (visual context)
                        if (selectedProduct != null)
                          WatadLabeledField(
                            label: 'الصنف المعروض',
                            child: Container(
                              height: 36,
                              constraints: const BoxConstraints(maxWidth: 245),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: colors.blue.tintBg,
                                borderRadius: BorderRadius.circular(6),
                                border:
                                    Border.all(color: colors.blue.tintBorder),
                              ),
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    selectedProduct.itemCode,
                                    style: context.tabularStyle(
                                      textTheme.labelSmall?.copyWith(
                                        color: colors.blue.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      selectedProduct.nameAr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // F2 Fast Product Omnibox + F3 Advanced Search
                        TapRegion(
                          groupId: _productTapGroup,
                          onTapOutside: (_) => _removeProductOverlay(),
                          child: CompositedTransformTarget(
                            link: _productLayerLink,
                            child: SizedBox(
                              width: 230,
                              child: CallbackShortcuts(
                                bindings: {
                                  const SingleActivator(
                                    LogicalKeyboardKey.arrowDown,
                                  ): () {
                                    if (_suggestions.isEmpty) return;
                                    setState(() {
                                      _highlightIndex = (_highlightIndex + 1) %
                                          _suggestions.length;
                                    });
                                    _productOverlay?.markNeedsBuild();
                                  },
                                  const SingleActivator(
                                    LogicalKeyboardKey.arrowUp,
                                  ): () {
                                    if (_suggestions.isEmpty) return;
                                    setState(() {
                                      _highlightIndex = (_highlightIndex -
                                              1 +
                                              _suggestions.length) %
                                          _suggestions.length;
                                    });
                                    _productOverlay?.markNeedsBuild();
                                  },
                                },
                                child: WatadTextField(
                                  label: 'تبديل الصنف (F2)',
                                  controller: _productCtrl,
                                  focusNode: _productFocus,
                                  hintText: 'باركود، كود، أو اسم الصنف...',
                                  prefixIcon:
                                      const Icon(Icons.qr_code_scanner, size: 15),
                                  suffixIcon: IconButton(
                                    tooltip: 'بحث متقدم عن صنف (F3)',
                                    onPressed: _openAdvancedProductSearch,
                                    icon: const Icon(Icons.search, size: 15),
                                  ),
                                  onChanged: (v) =>
                                      _onProductQueryChanged(v, products),
                                  onSubmitted: (v) =>
                                      _submitProductQuery(v, products),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Inline Compact Start/End Date Fields
                        WatadCompactDateRangeFields(
                          startLabel: 'من تاريخ',
                          endLabel: 'إلى تاريخ',
                          startDate: state.startDate,
                          endDate: state.endDate,
                          fieldWidth: 142,
                          toastController: _toast,
                          onChanged: notifier.setDateRange,
                        ),

                        // Warehouse
                        SizedBox(
                          width: 150,
                          child: WatadDropdownField<String?>(
                            label: 'المخزن',
                            value: warehouses
                                    .any((w) => w.id == state.warehouseId)
                                ? state.warehouseId
                                : null,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('كل المخازن'),
                              ),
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
                            onChanged: notifier.setWarehouseId,
                          ),
                        ),

                        // Movement Type
                        SizedBox(
                          width: 162,
                          child: WatadDropdownField<StockMovementType?>(
                            label: 'نوع الحركة',
                            value: state.typeFilter,
                            items: [
                              const DropdownMenuItem<StockMovementType?>(
                                value: null,
                                child: Text('كل أنواع الحركات'),
                              ),
                              for (final t in StockMovementType.values)
                                DropdownMenuItem<StockMovementType?>(
                                  value: t,
                                  child: Text(
                                    t.labelAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: notifier.setTypeFilter,
                          ),
                        ),

                        // Direction
                        SizedBox(
                          width: 132,
                          child:
                              WatadDropdownField<ItemMovementDirectionFilter>(
                            label: 'الاتجاه',
                            value: state.directionFilter,
                            items: [
                              for (final d in ItemMovementDirectionFilter.values)
                                DropdownMenuItem(
                                  value: d,
                                  child: Text(d.labelAr),
                                ),
                            ],
                            onChanged: (d) {
                              if (d != null) notifier.setDirectionFilter(d);
                            },
                          ),
                        ),

                        // Search Notes/Doc
                        SizedBox(
                          width: 175,
                          child: WatadTextField(
                            label: 'بحث',
                            controller: _searchCtrl,
                            hintText: 'رقم مستند، طرف، ملاحظة...',
                            prefixIcon: const Icon(Icons.filter_alt_outlined, size: 15),
                            suffixIcon: state.searchQuery.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      notifier.setSearchQuery('');
                                    },
                                    icon: const Icon(Icons.close, size: 14),
                                  )
                                : null,
                            onChanged: notifier.setSearchQuery,
                          ),
                        ),

                        if (state.hasActiveFilters)
                          SizedBox(
                            height: 36,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _searchCtrl.clear();
                                notifier.resetFilters();
                              },
                              icon: const Icon(Icons.refresh, size: 15),
                              label: const Text('إعادة ضبط'),
                            ),
                          ),
                      ],
                    ),
                  ),

                // 4. Expanded Ledger Table Workspace
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: WatadReportTableView<StockMovementEntry>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      grandTotalLabel:
                          'ملخص الحركات (${result.totalRowCount})',
                      selectedRowPredicate: (r) => _peekEntry?.id == r.id,
                      onRowTap: (row) => setState(() => _peekEntry = row),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Footer Bar
                WatadReportBottomFooter(
                  footerKey: const Key('item_movement_card_bottom_footer'),
                  statPills: [
                    if (selectedProduct != null)
                      WatadReportFooterStatPill(
                        label: selectedProduct.itemCode,
                        value: selectedProduct.nameAr,
                        palette: colors.blue,
                      ),
                    WatadReportFooterStatPill(
                      label: 'الحركات',
                      value: '${result.totalRowCount}',
                      palette: colors.teal,
                    ),
                    WatadReportFooterStatPill(
                      label: 'صافي التغير',
                      value: netChange >= 0
                          ? '+${_fmtQty(netChange)}'
                          : _fmtQty(netChange),
                      palette: netChange >= 0 ? colors.emerald : colors.rose,
                    ),
                    WatadReportFooterStatPill(
                      label: 'الرصيد الفعلي',
                      value: _fmtQty(card?.currentLiveStock ?? 0.0),
                      palette: colors.indigo,
                    ),
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: itemMovementColumns.length,
                  hasRows: result.totalRowCount > 0,
                  onOpenColumnChooser: _openColumnChooser,
                  onExportExcel: _exportExcel,
                  onOpenPdfPreview: _openPdfPreview,
                ),
              ],
            ),
          ),
        ),

        // Quick Peek Drill-Down Drawer (GRN / PI / PR / POS Receipt)
        if (drawer != null)
          Positioned.fill(
            child: isPosDrawer
                ? drawer
                : GestureDetector(
                    onTap: () => setState(() => _peekEntry = null),
                    child: Container(
                      color: colors.scrim,
                      alignment: AlignmentDirectional.centerEnd,
                      child: GestureDetector(
                        onTap: () {},
                        child: drawer,
                      ),
                    ),
                  ),
          ),
      ],
    );
  }
}
