import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../inventory_ops/models/inventory_ops_models.dart';
import '../../inventory_ops/models/stocktake_models.dart';
import '../../inventory_ops/providers/inventory_ops_providers.dart';
import '../../inventory_ops/providers/stocktakes_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../pos/providers/pos_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../purchasing/providers/purchase_returns_provider.dart';
import '../engine/stock_ledger_engine.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_preset.dart';

const String kItemMovementReportId = 'item_movement';

/// Holds a cross-module target product ID when jumping into [ItemMovementCardScreen]
/// from `ProductQuickPeekDrawer` or `InventoryStockReportScreen`.
class SelectedItemMovementProductIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? productId) {
    state = productId;
  }
}

final selectedItemMovementProductIdProvider =
    NotifierProvider<SelectedItemMovementProductIdNotifier, String?>(
  SelectedItemMovementProductIdNotifier.new,
);

enum ItemMovementDirectionFilter {
  all('الكل'),
  inbound('وارد فقط (+)'),
  outbound('منصرف فقط (-)');

  const ItemMovementDirectionFilter(this.labelAr);
  final String labelAr;
}

String _fmtMQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtMMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtMTs(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

final List<WatadReportColumn<StockMovementEntry>> itemMovementColumns = [
  WatadReportColumn<StockMovementEntry>(
    id: 'timestamp',
    label: 'التاريخ والوقت',
    category: WatadReportColumnCategory.identity,
    width: 146,
    isNumeric: true,
    stringValue: (r) => _fmtMTs(r.timestamp),
    numericValue: (r) => r.timestamp.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'type',
    label: 'نوع الحركة',
    category: WatadReportColumnCategory.identity,
    width: 168,
    alignment: TextAlign.center,
    stringValue: (r) => r.type.labelAr,
    cellBuilder: (ctx, r, col) {
      final pal = r.type.colorKey.resolve(ctx.watadColors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.type.labelAr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'directionLabel',
    label: 'الاتجاه',
    category: WatadReportColumnCategory.stock,
    width: 82,
    alignment: TextAlign.center,
    defaultVisible: false,
    stringValue: (r) => r.directionLabel,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final pal = r.isInbound ? colors.emerald : colors.rose;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.directionLabel,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'docCode',
    label: 'رقم المستند',
    category: WatadReportColumnCategory.identity,
    width: 132,
    isNumeric: true,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.docCode,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              r.docCode,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ctx.tabularStyle(
                Theme.of(ctx).textTheme.labelMedium?.copyWith(
                      color: colors.indigo.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.open_in_new,
            size: 12,
            color: colors.textMuted,
          ),
        ],
      );
    },
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'counterpartyName',
    label: 'الطرف المقابل / الكاشير',
    category: WatadReportColumnCategory.identity,
    width: 190,
    stringValue: (r) => r.counterpartyName,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'warehouseName',
    label: 'المخزن',
    category: WatadReportColumnCategory.stock,
    width: 145,
    stringValue: (r) => r.warehouseName,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'unitName',
    label: 'الوحدة',
    category: WatadReportColumnCategory.stock,
    width: 78,
    alignment: TextAlign.center,
    defaultVisible: false,
    stringValue: (r) => r.unitName,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'balanceBefore',
    label: 'الرصيد قبل',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    stringValue: (r) => _fmtMQty(r.balanceBefore),
    numericValue: (r) => r.balanceBefore,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'qtyIn',
    label: 'الوارد (+)',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => r.qtyIn > 0 ? '+${_fmtMQty(r.qtyIn)}' : '—',
    numericValue: (r) => r.qtyIn,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      if (r.qtyIn <= 0) {
        return Text(
          '—',
          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
        );
      }
      return Text(
        '+${_fmtMQty(r.qtyIn)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ctx.tabularStyle(
          Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: colors.emerald.primary,
                fontWeight: FontWeight.w800,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'qtyOut',
    label: 'المنصرف (-)',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => r.qtyOut > 0 ? '-${_fmtMQty(r.qtyOut)}' : '—',
    numericValue: (r) => r.qtyOut,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      if (r.qtyOut <= 0) {
        return Text(
          '—',
          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
        );
      }
      return Text(
        '-${_fmtMQty(r.qtyOut)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ctx.tabularStyle(
          Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: colors.rose.primary,
                fontWeight: FontWeight.w800,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'balanceAfter',
    label: 'الرصيد بعد',
    category: WatadReportColumnCategory.stock,
    width: 102,
    alignment: TextAlign.end,
    isNumeric: true,
    stringValue: (r) => _fmtMQty(r.balanceAfter),
    numericValue: (r) => r.balanceAfter,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final pal = r.balanceAfter < 0 ? colors.rose : colors.indigo;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          _fmtMQty(r.balanceAfter),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ctx.tabularStyle(
            Theme.of(ctx).textTheme.labelSmall?.copyWith(
                  color: pal.primary,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ),
      );
    },
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'unitCostOrPrice',
    label: 'التكلفة / السعر',
    category: WatadReportColumnCategory.pricingCost,
    width: 118,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    stringValue: (r) => _fmtMMoney(r.unitCostOrPrice),
    numericValue: (r) => r.unitCostOrPrice,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'movementValue',
    label: 'قيمة الحركة',
    category: WatadReportColumnCategory.valuationProfit,
    width: 124,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtMMoney(r.movementValue),
    numericValue: (r) => r.movementValue,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'batchOrRef',
    label: 'التشغيلة / المرجع',
    category: WatadReportColumnCategory.expiryPromo,
    width: 170,
    defaultVisible: false,
    stringValue: (r) => r.batchOrRef.isEmpty ? '—' : r.batchOrRef,
  ),
  WatadReportColumn<StockMovementEntry>(
    id: 'notes',
    label: 'ملاحظات',
    category: WatadReportColumnCategory.identity,
    width: 210,
    defaultVisible: false,
    stringValue: (r) => r.notes.isEmpty ? '—' : r.notes,
  ),
];

@immutable
class ItemMovementReportState {
  const ItemMovementReportState({
    this.productId,
    this.startDate,
    this.endDate,
    this.warehouseId,
    this.typeFilter,
    this.directionFilter = ItemMovementDirectionFilter.all,
    this.searchQuery = '',
    this.sortColumnId = 'timestamp',
    this.sortAscending = true,
    this.visibleColumnIds = const [
      'timestamp',
      'type',
      'docCode',
      'counterpartyName',
      'warehouseName',
      'balanceBefore',
      'qtyIn',
      'qtyOut',
      'balanceAfter',
      'unitCostOrPrice',
    ],
    this.activePresetId = 'preset_im_detailed',
  });

  final String? productId;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? warehouseId;
  final StockMovementType? typeFilter;
  final ItemMovementDirectionFilter directionFilter;
  final String searchQuery;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  List<WatadReportColumn<StockMovementEntry>> get visibleColumns {
    final byId = {for (final c in itemMovementColumns) c.id: c};
    return [
      for (final id in visibleColumnIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  int get activeFilterCount {
    var c = 0;
    if (startDate != null || endDate != null) c++;
    if (warehouseId != null) c++;
    if (typeFilter != null) c++;
    if (directionFilter != ItemMovementDirectionFilter.all) c++;
    if (searchQuery.trim().isNotEmpty) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  ItemMovementReportState copyWith({
    String? productId,
    bool clearProduct = false,
    DateTime? startDate,
    bool clearStart = false,
    DateTime? endDate,
    bool clearEnd = false,
    String? warehouseId,
    bool clearWarehouse = false,
    StockMovementType? typeFilter,
    bool clearTypeFilter = false,
    ItemMovementDirectionFilter? directionFilter,
    String? searchQuery,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return ItemMovementReportState(
      productId: clearProduct ? null : (productId ?? this.productId),
      startDate: clearStart ? null : (startDate ?? this.startDate),
      endDate: clearEnd ? null : (endDate ?? this.endDate),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      directionFilter: directionFilter ?? this.directionFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      sortColumnId:
          clearSortColumn ? null : (sortColumnId ?? this.sortColumnId),
      sortAscending: sortAscending ?? this.sortAscending,
      visibleColumnIds: visibleColumnIds ?? this.visibleColumnIds,
      activePresetId:
          clearActivePreset ? null : (activePresetId ?? this.activePresetId),
    );
  }
}

class ItemMovementReportNotifier extends Notifier<ItemMovementReportState> {
  @override
  ItemMovementReportState build() => const ItemMovementReportState();

  void setProductId(String productId) {
    state = state.copyWith(productId: productId);
  }

  void setDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      startDate: start,
      clearStart: start == null,
      endDate: end,
      clearEnd: end == null,
    );
  }

  void setWarehouseId(String? warehouseId) {
    state = state.copyWith(
      warehouseId: warehouseId,
      clearWarehouse: warehouseId == null,
    );
  }

  void setTypeFilter(StockMovementType? type) {
    state = state.copyWith(
      typeFilter: type,
      clearTypeFilter: type == null,
    );
  }

  void setDirectionFilter(ItemMovementDirectionFilter direction) {
    state = state.copyWith(directionFilter: direction);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void toggleSort(String columnId) {
    if (state.sortColumnId == columnId) {
      state = state.copyWith(
        sortAscending: !state.sortAscending,
        clearActivePreset: true,
      );
    } else {
      state = state.copyWith(
        sortColumnId: columnId,
        sortAscending: true,
        clearActivePreset: true,
      );
    }
  }

  void setVisibleColumns(List<String> ids) {
    if (ids.isEmpty) return;
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(ids),
      clearActivePreset: true,
    );
  }

  void applyPreset(WatadReportPreset preset) {
    final direction = switch (preset.id) {
      'preset_im_inbound' => ItemMovementDirectionFilter.inbound,
      'preset_im_outbound' => ItemMovementDirectionFilter.outbound,
      _ => ItemMovementDirectionFilter.all,
    };
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      sortColumnId: preset.sortColumnId,
      clearSortColumn: preset.sortColumnId == null,
      sortAscending: preset.sortAscending,
      directionFilter: direction,
      activePresetId: preset.id,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      clearStart: true,
      clearEnd: true,
      clearWarehouse: true,
      clearTypeFilter: true,
      directionFilter: ItemMovementDirectionFilter.all,
      searchQuery: '',
    );
  }
}

final itemMovementReportProvider =
    NotifierProvider<ItemMovementReportNotifier, ItemMovementReportState>(
  ItemMovementReportNotifier.new,
);

/// Resolves the effective selected [WatadProduct] — checking cross-module handoff
/// (`selectedItemMovementProductIdProvider`), explicit `state.productId`, or
/// automatically picking the first product with live movements so standalone
/// open opens rich and immediately actionable.
final itemMovementSelectedProductProvider = Provider<WatadProduct?>((ref) {
  final products = ref.watch(productsProvider).products;
  if (products.isEmpty) return null;

  final handoffId = ref.watch(selectedItemMovementProductIdProvider);
  final stateId = ref.watch(
    itemMovementReportProvider.select((s) => s.productId),
  );
  final targetId = handoffId ?? stateId;

  if (targetId != null) {
    for (final p in products) {
      if (p.id == targetId) return p;
    }
  }

  final grns = ref.watch(goodsReceiptsProvider);
  final pis = ref.watch(purchaseInvoicesProvider);
  final txs = ref.watch(posTransactionsProvider);
  final transfers = ref.watch(warehouseTransfersProvider);
  final wastes = ref.watch(wasteAdjustmentsProvider);
  final stocktakes = ref.watch(stocktakesProvider);

  final activeProdIds = <String>{
    for (final g in grns)
      for (final l in g.lines) l.productId,
    for (final i in pis)
      for (final l in i.lines) l.productId,
    for (final t in txs)
      for (final l in t.lines) l.productId,
    for (final tr in transfers)
      if (tr.status == WarehouseTransferStatus.posted)
        for (final l in tr.lines) l.productId,
    for (final w in wastes)
      if (w.status == WasteAdjustmentStatus.posted)
        for (final l in w.lines) l.productId,
    for (final s in stocktakes)
      if (s.status == StocktakeStatus.posted)
        for (final l in s.lines) l.productId,
  };

  for (final p in products) {
    if (activeProdIds.contains(p.id)) return p;
  }
  return products.first;
});

/// Reconciled ledger card output (`openingBalance`, `totalIn`, `totalOut`,
/// `closingBalance`, `currentLiveStock`, `closingCostValue`, and `entries`).
final itemMovementCardResultProvider =
    Provider<ItemMovementCardResult?>((ref) {
  final product = ref.watch(itemMovementSelectedProductProvider);
  if (product == null) return null;

  final grns = ref.watch(goodsReceiptsProvider);
  final pis = ref.watch(purchaseInvoicesProvider);
  final prs = ref.watch(purchaseReturnsProvider);
  final txs = ref.watch(posTransactionsProvider);
  final transfers = ref.watch(warehouseTransfersProvider);
  final wastes = ref.watch(wasteAdjustmentsProvider);
  final stocktakes = ref.watch(stocktakesProvider);
  final warehouses = ref.watch(warehousesProvider);
  final units = ref.watch(unitsProvider);

  final warehouseId = ref.watch(
    itemMovementReportProvider.select((s) => s.warehouseId),
  );
  final startDate = ref.watch(
    itemMovementReportProvider.select((s) => s.startDate),
  );
  final endDate = ref.watch(
    itemMovementReportProvider.select((s) => s.endDate),
  );

  return StockLedgerEngine.buildItemMovementCard(
    product: product,
    goodsReceipts: grns,
    purchaseInvoices: pis,
    purchaseReturns: prs,
    posTransactions: txs,
    warehouseTransfers: transfers,
    wasteAdjustments: wastes,
    stocktakes: stocktakes,
    warehouses: warehouses,
    units: units,
    warehouseId: warehouseId,
    startDate: startDate,
    endDate: endDate,
  );
});

/// Table-ready filtered & sorted result consumed by [WatadReportTableView],
/// Excel exporter, and PDF exporter.
final itemMovementReportResultProvider =
    Provider<WatadReportResult<StockMovementEntry>>((ref) {
  final card = ref.watch(itemMovementCardResultProvider);
  final state = ref.watch(itemMovementReportProvider);

  if (card == null) {
    return const WatadReportResult<StockMovementEntry>(
      flatRows: [],
      sections: [],
      grandTotals: {},
      isGrouped: false,
    );
  }

  final q = state.searchQuery.trim().toLowerCase();
  final filtered = card.entries.where((e) {
    if (state.typeFilter != null && e.type != state.typeFilter) return false;
    switch (state.directionFilter) {
      case ItemMovementDirectionFilter.all:
        break;
      case ItemMovementDirectionFilter.inbound:
        if (!e.isInbound) return false;
      case ItemMovementDirectionFilter.outbound:
        if (e.isInbound) return false;
    }
    if (q.isNotEmpty) {
      final hit = e.docCode.toLowerCase().contains(q) ||
          e.counterpartyName.toLowerCase().contains(q) ||
          e.warehouseName.toLowerCase().contains(q) ||
          e.batchOrRef.toLowerCase().contains(q) ||
          e.notes.toLowerCase().contains(q);
      if (!hit) return false;
    }
    return true;
  }).toList(growable: false);

  return WatadReportEngine.process<StockMovementEntry>(
    rows: filtered,
    visibleColumns: state.visibleColumns,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
  );
});
