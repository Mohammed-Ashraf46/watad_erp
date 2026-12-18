import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../workspace/navigation_registry.dart';
import '../engine/watad_report_engine.dart';
import '../models/inventory_stock_report_models.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_preset.dart';
import 'item_movement_report_provider.dart';

String _fmtQtyText(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtMoneyText(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtOfferEndText(InventoryStockRow row) {
  final end = row.offerEndDate;
  if (end == null) return '—';
  final d =
      '${end.year}-${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';
  final days = row.daysUntilOfferEndAt();
  if (days == null) return d;
  if (days < 0) return '$d (منتهي)';
  if (days == 0) return '$d (اليوم)';
  return '$d ($daysي)';
}

String _fmtExpiryText(InventoryStockRow row) {
  final exp = row.expiryDate;
  if (exp == null) return '—';
  final d =
      '${exp.year}-${exp.month.toString().padLeft(2, '0')}-${exp.day.toString().padLeft(2, '0')}';
  final days = row.daysUntilExpiryAt();
  if (days == null) return d;
  if (days < 0) return '$d (منتهي)';
  return '$d ($daysي)';
}

/// Complete 19-column registry for the Dynamic Warehouse Stock & Valuation Report.
final List<WatadReportColumn<InventoryStockRow>> inventoryStockColumns = [
  WatadReportColumn<InventoryStockRow>(
    id: 'code',
    label: 'كود الصنف',
    category: WatadReportColumnCategory.identity,
    width: 96,
    isNumeric: true,
    stringValue: (r) => r.code,
    numericValue: (r) => double.tryParse(r.code),
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'barcode',
    label: 'الباركود',
    category: WatadReportColumnCategory.identity,
    width: 126,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.barcode.isEmpty ? '—' : r.barcode,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'name',
    label: 'اسم الصنف',
    category: WatadReportColumnCategory.identity,
    width: 242,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.name,
    cellBuilder: (context, r, col) {
      final colors = context.watadColors;
      return Row(
        children: [
          Expanded(
            child: Text(
              r.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(width: 4),
          Consumer(
            builder: (ctx, ref, _) => Tooltip(
              message: 'حركة الصنف (كارت الصنف)',
              child: InkWell(
                onTap: () {
                  ref
                      .read(selectedItemMovementProductIdProvider.notifier)
                      .select(r.productId);
                  ref
                      .read(itemMovementReportProvider.notifier)
                      .setProductId(r.productId);
                  ref.read(workspaceProvider.notifier).openNavScreen(
                        WatadNavigationRegistry.itemMovementReportItem,
                      );
                },
                splashFactory: NoSplash.splashFactory,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.blue.tintBg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.blue.tintBorder),
                  ),
                  child: Icon(
                    Icons.timeline_outlined,
                    size: 13,
                    color: colors.blue.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'merchandisePath',
    label: 'التصنيف (القطاع / المجموعة)',
    category: WatadReportColumnCategory.identity,
    width: 205,
    defaultVisible: false,
    stringValue: (r) => r.merchandisePath,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'warehouseName',
    label: 'المخزن',
    category: WatadReportColumnCategory.stock,
    width: 155,
    stringValue: (r) => r.warehouseName,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'supplierName',
    label: 'المورد',
    category: WatadReportColumnCategory.identity,
    width: 175,
    defaultVisible: false,
    stringValue: (r) => r.supplierName,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'unitName',
    label: 'الوحدة',
    category: WatadReportColumnCategory.stock,
    width: 82,
    alignment: TextAlign.center,
    stringValue: (r) => r.unitName,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'quantity',
    label: 'الكمية',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtQtyText(r.quantity),
    numericValue: (r) => r.quantity,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'minStock',
    label: 'حد الطلب',
    category: WatadReportColumnCategory.stock,
    width: 88,
    alignment: TextAlign.end,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtQtyText(r.minStock),
    numericValue: (r) => r.minStock,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'averageCost',
    label: 'متوسط التكلفة',
    category: WatadReportColumnCategory.pricingCost,
    width: 118,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    stringValue: (r) => _fmtMoneyText(r.averageCost),
    numericValue: (r) => r.averageCost,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'lastNetCost',
    label: 'آخر تكلفة',
    category: WatadReportColumnCategory.pricingCost,
    width: 114,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    stringValue: (r) => _fmtMoneyText(r.lastNetCost),
    numericValue: (r) => r.lastNetCost,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'sellingPrice',
    label: 'سعر البيع',
    category: WatadReportColumnCategory.pricingCost,
    width: 114,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    stringValue: (r) => _fmtMoneyText(r.sellingPrice),
    numericValue: (r) => r.sellingPrice,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'promoPrice',
    label: 'سعر العرض',
    category: WatadReportColumnCategory.expiryPromo,
    width: 120,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    stringValue: (r) =>
        r.hasActivePromo ? _fmtMoneyText(r.promoPrice!) : '—',
    numericValue: (r) => r.promoPrice,
    cellBuilder: (context, r, col) {
      if (!r.hasActivePromo) {
        return Text(
          '—',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.watadColors.textMuted,
              ),
        );
      }
      final colors = context.watadColors;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: colors.emerald.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.emerald.tintBorder),
        ),
        child: Text(
          _fmtMoneyText(r.promoPrice!),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tabularStyle(
            Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.emerald.primary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      );
    },
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'totalCostValue',
    label: 'إجمالي التكلفة',
    category: WatadReportColumnCategory.valuationProfit,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtMoneyText(r.totalCostValue),
    numericValue: (r) => r.totalCostValue,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'totalSellingValue',
    label: 'إجمالي البيع',
    category: WatadReportColumnCategory.valuationProfit,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtMoneyText(r.totalSellingValue),
    numericValue: (r) => r.totalSellingValue,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'expectedProfit',
    label: 'الربح المتوقع',
    category: WatadReportColumnCategory.valuationProfit,
    width: 128,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtMoneyText(r.expectedProfit),
    numericValue: (r) => r.expectedProfit,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'profitMarginPercent',
    label: 'نسبة الربح %',
    category: WatadReportColumnCategory.valuationProfit,
    width: 102,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) =>
        '${WatadProduct.formatNumber(r.profitMarginPercent, decimals: 1)}%',
    numericValue: (r) => r.profitMarginPercent,
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'offerEndDate',
    label: 'تاريخ انتهاء العرض',
    category: WatadReportColumnCategory.expiryPromo,
    width: 192,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.activePromoCampaignCount > 1
        ? '${_fmtOfferEndText(r)} (+${r.activePromoCampaignCount - 1} مجلة)'
        : _fmtOfferEndText(r),
    numericValue: (r) => r.daysUntilOfferEndAt()?.toDouble(),
    cellBuilder: (context, r, col) {
      final colors = context.watadColors;
      final days = r.daysUntilOfferEndAt();
      if (days == null) {
        return Text(
          '—',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
        );
      }
      final pal = days < 0
          ? colors.rose
          : (days <= 3 ? colors.amber : colors.emerald);
      final mainPill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          _fmtOfferEndText(r),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tabularStyle(
            Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: pal.primary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      );
      if (r.activePromoCampaignCount <= 1) {
        return mainPill;
      }
      final tip = [
        'المنتج مشمول في ${r.activePromoCampaignCount} مجلات نشطة (تم عرض أبعد تاريخ انتهاء):',
        ...r.activePromoCampaignSummaries,
      ].join('\n');
      return Tooltip(
        message: tip,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: mainPill),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: colors.indigo.tintBg,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: colors.indigo.tintBorder),
              ),
              child: Text(
                '+${r.activePromoCampaignCount - 1} مجلة',
                style: context.tabularStyle(
                  Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colors.indigo.primary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'expiryDate',
    label: 'صلاحية التشغيلة (المخزن)',
    category: WatadReportColumnCategory.expiryPromo,
    width: 155,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    stringValue: _fmtExpiryText,
    numericValue: (r) => r.daysUntilExpiryAt()?.toDouble(),
    cellBuilder: (context, r, col) {
      final colors = context.watadColors;
      final days = r.daysUntilExpiryAt();
      if (days == null) {
        return Text(
          '—',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
        );
      }
      final pal = days <= 15
          ? colors.rose
          : (days <= 60 ? colors.amber : colors.teal);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          _fmtExpiryText(r),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tabularStyle(
            Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: pal.primary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      );
    },
  ),
  WatadReportColumn<InventoryStockRow>(
    id: 'stockStatus',
    label: 'حالة الرصيد',
    category: WatadReportColumnCategory.stock,
    width: 105,
    alignment: TextAlign.center,
    stringValue: (r) => r.healthLabel.labelAr,
    cellBuilder: (context, r, col) {
      final pal = r.healthLabel.colorKey.resolve(context.watadColors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.healthLabel.labelAr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
        ),
      );
    },
  ),
];

/// Immutable filter, column visibility, grouping, and sorting state.
@immutable
class InventoryStockReportState {
  const InventoryStockReportState({
    this.searchQuery = '',
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.warehouseId,
    this.supplierId,
    this.stockStatusFilter = InventoryStockStatusFilter.all,
    this.offerExpiryFilter = InventoryOfferExpiryFilter.all,
    this.offerStartDate,
    this.offerEndDate,
    this.onlyActivePromos = false,
    this.hideZeroStock = false,
    this.perWarehouseRows = true,
    this.groupBy = InventoryStockGroupBy.none,
    this.sortColumnId = 'totalCostValue',
    this.sortAscending = false,
    this.visibleColumnIds = const [
      'code',
      'name',
      'warehouseName',
      'unitName',
      'quantity',
      'averageCost',
      'sellingPrice',
      'totalCostValue',
      'totalSellingValue',
      'expectedProfit',
      'profitMarginPercent',
      'stockStatus',
    ],
    this.activePresetId = 'preset_cost_sell_profit',
  });

  final String searchQuery;
  final MerchandiseFilterSelection merchandiseFilter;
  final String? warehouseId;
  final String? supplierId;
  final InventoryStockStatusFilter stockStatusFilter;
  final InventoryOfferExpiryFilter offerExpiryFilter;
  final DateTime? offerStartDate;
  final DateTime? offerEndDate;
  final bool onlyActivePromos;
  final bool hideZeroStock;
  final bool perWarehouseRows;
  final InventoryStockGroupBy groupBy;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  List<WatadReportColumn<InventoryStockRow>> get visibleColumns {
    final byId = {for (final c in inventoryStockColumns) c.id: c};
    final out = <WatadReportColumn<InventoryStockRow>>[];
    for (final id in visibleColumnIds) {
      final col = byId[id];
      if (col != null) out.add(col);
    }
    return out;
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (!merchandiseFilter.isEmpty) c++;
    if (warehouseId != null) c++;
    if (supplierId != null) c++;
    if (stockStatusFilter != InventoryStockStatusFilter.all) c++;
    if (offerExpiryFilter != InventoryOfferExpiryFilter.all) c++;
    if (offerStartDate != null || offerEndDate != null) c++;
    if (onlyActivePromos) c++;
    if (hideZeroStock) c++;
    if (groupBy != InventoryStockGroupBy.none) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  InventoryStockReportState copyWith({
    String? searchQuery,
    MerchandiseFilterSelection? merchandiseFilter,
    String? warehouseId,
    bool clearWarehouse = false,
    String? supplierId,
    bool clearSupplier = false,
    InventoryStockStatusFilter? stockStatusFilter,
    InventoryOfferExpiryFilter? offerExpiryFilter,
    DateTime? offerStartDate,
    bool clearOfferStart = false,
    DateTime? offerEndDate,
    bool clearOfferEnd = false,
    bool? onlyActivePromos,
    bool? hideZeroStock,
    bool? perWarehouseRows,
    InventoryStockGroupBy? groupBy,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return InventoryStockReportState(
      searchQuery: searchQuery ?? this.searchQuery,
      merchandiseFilter: merchandiseFilter ?? this.merchandiseFilter,
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      stockStatusFilter: stockStatusFilter ?? this.stockStatusFilter,
      offerExpiryFilter: offerExpiryFilter ?? this.offerExpiryFilter,
      offerStartDate:
          clearOfferStart ? null : (offerStartDate ?? this.offerStartDate),
      offerEndDate: clearOfferEnd ? null : (offerEndDate ?? this.offerEndDate),
      onlyActivePromos: onlyActivePromos ?? this.onlyActivePromos,
      hideZeroStock: hideZeroStock ?? this.hideZeroStock,
      perWarehouseRows: perWarehouseRows ?? this.perWarehouseRows,
      groupBy: groupBy ?? this.groupBy,
      sortColumnId:
          clearSortColumn ? null : (sortColumnId ?? this.sortColumnId),
      sortAscending: sortAscending ?? this.sortAscending,
      visibleColumnIds: visibleColumnIds ?? this.visibleColumnIds,
      activePresetId:
          clearActivePreset ? null : (activePresetId ?? this.activePresetId),
    );
  }
}

/// Pure multi-criteria filtering engine decoupled from Riverpod for direct testing.
abstract final class InventoryStockReportEngine {
  static List<InventoryStockRow> filterRows({
    required List<InventoryStockRow> rows,
    required InventoryStockReportState filter,
    required MerchandiseHierarchyResolver resolver,
    DateTime? now,
  }) {
    final q = filter.searchQuery.trim().toLowerCase();
    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);

    return [
      for (final row in rows)
        if (_matches(row, filter, resolver, q, today, refNow)) row,
    ];
  }

  static bool _matches(
    InventoryStockRow row,
    InventoryStockReportState f,
    MerchandiseHierarchyResolver resolver,
    String q,
    DateTime today,
    DateTime now,
  ) {
    if (q.isNotEmpty) {
      final hit = row.name.toLowerCase().contains(q) ||
          row.code.toLowerCase().contains(q) ||
          row.barcode.toLowerCase().contains(q) ||
          row.warehouseName.toLowerCase().contains(q) ||
          row.supplierName.toLowerCase().contains(q);
      if (!hit) return false;
    }

    if (!f.merchandiseFilter.isEmpty) {
      if (!resolver.matchesFilter(
        productCategoryId: row.product.categoryId,
        sectorId: f.merchandiseFilter.sectorId,
        departmentId: f.merchandiseFilter.departmentId,
        groupId: f.merchandiseFilter.groupId,
      )) {
        return false;
      }
    }

    if (f.warehouseId != null && row.warehouseId != f.warehouseId) {
      return false;
    }

    if (f.supplierId != null && row.supplierId != f.supplierId) {
      return false;
    }

    if (f.hideZeroStock && row.quantity == 0) {
      return false;
    }

    if (f.onlyActivePromos && !row.hasActivePromo) {
      return false;
    }

    switch (f.stockStatusFilter) {
      case InventoryStockStatusFilter.all:
        break;
      case InventoryStockStatusFilter.positive:
        if (row.quantity <= 0) return false;
      case InventoryStockStatusFilter.low:
        if (row.healthLabel != InventoryStockHealthLabel.low) return false;
      case InventoryStockStatusFilter.critical:
        if (row.healthLabel != InventoryStockHealthLabel.critical) return false;
      case InventoryStockStatusFilter.zero:
        if (row.quantity != 0) return false;
      case InventoryStockStatusFilter.negative:
        if (row.quantity >= 0) return false;
    }

    switch (f.offerExpiryFilter) {
      case InventoryOfferExpiryFilter.all:
        break;
      case InventoryOfferExpiryFilter.activeOffer:
        if (!row.hasActivePromo || row.offerEndDate == null) return false;
      case InventoryOfferExpiryFilter.within3Days:
        final days = row.daysUntilOfferEndAt(now);
        if (days == null || days < 0 || days > 3) return false;
      case InventoryOfferExpiryFilter.within7Days:
        final days = row.daysUntilOfferEndAt(now);
        if (days == null || days < 0 || days > 7) return false;
      case InventoryOfferExpiryFilter.within30Days:
        final days = row.daysUntilOfferEndAt(now);
        if (days == null || days < 0 || days > 30) return false;
      case InventoryOfferExpiryFilter.withoutOffer:
        if (row.hasActivePromo || row.offerEndDate != null) return false;
    }

    if (f.offerStartDate != null || f.offerEndDate != null) {
      final offerEnd = row.offerEndDate;
      if (offerEnd == null) return false;
      final offerDay = DateTime(offerEnd.year, offerEnd.month, offerEnd.day);
      if (f.offerStartDate != null) {
        final s = DateTime(
          f.offerStartDate!.year,
          f.offerStartDate!.month,
          f.offerStartDate!.day,
        );
        if (offerDay.isBefore(s)) return false;
      }
      if (f.offerEndDate != null) {
        final e = DateTime(
          f.offerEndDate!.year,
          f.offerEndDate!.month,
          f.offerEndDate!.day,
        );
        if (offerDay.isAfter(e)) return false;
      }
    }

    return true;
  }
}

class InventoryStockReportNotifier extends Notifier<InventoryStockReportState> {
  @override
  InventoryStockReportState build() => const InventoryStockReportState();

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setMerchandiseFilter(MerchandiseFilterSelection selection) {
    state = state.copyWith(merchandiseFilter: selection);
  }

  void setWarehouseId(String? warehouseId) {
    state = state.copyWith(
      warehouseId: warehouseId,
      clearWarehouse: warehouseId == null,
    );
  }

  void setSupplierId(String? supplierId) {
    state = state.copyWith(
      supplierId: supplierId,
      clearSupplier: supplierId == null,
    );
  }

  void setStockStatusFilter(InventoryStockStatusFilter status) {
    state = state.copyWith(stockStatusFilter: status);
  }

  void setOfferExpiryFilter(InventoryOfferExpiryFilter filter) {
    state = state.copyWith(offerExpiryFilter: filter);
  }

  void setOfferDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      offerStartDate: start,
      clearOfferStart: start == null,
      offerEndDate: end,
      clearOfferEnd: end == null,
    );
  }

  void setOnlyActivePromos(bool value) {
    state = state.copyWith(onlyActivePromos: value);
  }

  void setHideZeroStock(bool value) {
    state = state.copyWith(hideZeroStock: value);
  }

  void setPerWarehouseRows(bool value) {
    state = state.copyWith(perWarehouseRows: value);
  }

  void setGroupBy(InventoryStockGroupBy groupBy) {
    state = state.copyWith(groupBy: groupBy, clearActivePreset: true);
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

  void setVisibleColumns(List<String> columnIds) {
    if (columnIds.isEmpty) return;
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(columnIds),
      clearActivePreset: true,
    );
  }

  void applyPreset(WatadReportPreset preset) {
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      groupBy: InventoryStockGroupBy.fromKey(preset.groupByKey),
      sortColumnId: preset.sortColumnId,
      clearSortColumn: preset.sortColumnId == null,
      sortAscending: preset.sortAscending,
      activePresetId: preset.id,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      searchQuery: '',
      merchandiseFilter: const MerchandiseFilterSelection(),
      clearWarehouse: true,
      clearSupplier: true,
      stockStatusFilter: InventoryStockStatusFilter.all,
      offerExpiryFilter: InventoryOfferExpiryFilter.all,
      clearOfferStart: true,
      clearOfferEnd: true,
      onlyActivePromos: false,
      hideZeroStock: false,
      groupBy: InventoryStockGroupBy.none,
    );
  }
}

final inventoryStockReportProvider = NotifierProvider<
    InventoryStockReportNotifier, InventoryStockReportState>(
  InventoryStockReportNotifier.new,
);

/// Raw live inventory rows joining Products, Warehouses, Categories (3-level),
/// Units, Partners (Suppliers), Active Promotions, and PI/GRN Expiry batches.
final inventoryStockRowsRawProvider =
    Provider<List<InventoryStockRow>>((ref) {
  final products = ref.watch(productsProvider).products;
  final warehouses = ref.watch(warehousesProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);
  final units = ref.watch(unitsProvider);
  final partners = ref.watch(partnersProvider);
  final activeOffers = ref.watch(activeProductOffersProvider);
  final invoices = ref.watch(purchaseInvoicesProvider);
  final grns = ref.watch(goodsReceiptsProvider);
  final state = ref.watch(inventoryStockReportProvider);

  final whById = {for (final w in warehouses) w.id: w};
  final unitById = {for (final u in units) u.id: u};
  final supplierIdByName = <String, String>{
    for (final p in partners)
      if (p.isSupplier) p.nameAr.trim(): p.id,
  };

  // Build earliest recorded expiry date & batch per (productId, warehouseId)
  // and fallback per productId from posted PIs & posted/invoiced GRNs.
  final expiryByProdWh = <String, ({DateTime expiry, String? batch})>{};
  final expiryByProd = <String, ({DateTime expiry, String? batch})>{};

  void considerExpiry(
    String prodId,
    String whId,
    DateTime? exp,
    String? batch,
  ) {
    if (exp == null) return;
    final key = '${prodId}__$whId';
    final existingWh = expiryByProdWh[key];
    if (existingWh == null || exp.isBefore(existingWh.expiry)) {
      expiryByProdWh[key] = (expiry: exp, batch: batch);
    }
    final existingProd = expiryByProd[prodId];
    if (existingProd == null || exp.isBefore(existingProd.expiry)) {
      expiryByProd[prodId] = (expiry: exp, batch: batch);
    }
  }

  for (final inv in invoices) {
    if (inv.status != PurchaseInvoiceStatus.posted) continue;
    for (final l in inv.lines) {
      considerExpiry(l.productId, inv.warehouseId, l.expiryDate, l.batchNumber);
    }
  }
  for (final grn in grns) {
    if (grn.status == GoodsReceiptStatus.draft ||
        grn.status == GoodsReceiptStatus.cancelled) {
      continue;
    }
    for (final l in grn.lines) {
      considerExpiry(l.productId, grn.warehouseId, l.expiryDate, l.batchNumber);
    }
  }

  final splitByWarehouse = state.perWarehouseRows ||
      state.warehouseId != null ||
      state.groupBy == InventoryStockGroupBy.warehouse;

  final rows = <InventoryStockRow>[];
  for (final p in products) {
    final path = resolver.resolvePath(p.categoryId);
    final sectorName = path.sector?.nameAr ?? 'غير مصنف';
    final departmentName = path.department?.nameAr ?? '—';
    final groupName = path.group?.nameAr ?? '—';
    final breadcrumb =
        path.fullBreadcrumb.isEmpty ? 'غير مصنف' : path.fullBreadcrumb;

    final base = p.baseUnit;
    final unitName = unitById[base.unitId]?.nameAr ?? 'قطعة';
    final primaryBarcode = base.barcodes.isNotEmpty
        ? base.barcodes.first.barcode
        : (p.pluCode ?? '');

    final primarySupName = p.primarySupplierName;
    String? supId = supplierIdByName[primarySupName.trim()];
    if (supId == null) {
      for (final link in p.suppliers) {
        final found = supplierIdByName[link.supplierName.trim()];
        if (found != null) {
          supId = found;
          break;
        }
      }
    }

    final offer = activeOffers[p.id];
    final promoPrice = offer?.promoPrice ??
        (p.isPromoActive(base) ? base.promoPrice : null);
    final promoCampaignName = offer?.campaignName;
    final promoEndDate = offer?.farthestActiveEndDate;
    final activePromoCount = offer?.activeCampaignCount ?? 0;
    final activePromoSummaries = offer?.activeCampaignSummaries ?? const [];

    if (splitByWarehouse && p.warehouseStocks.isNotEmpty) {
      for (final ws in p.warehouseStocks) {
        final whName = whById[ws.warehouseId]?.name ?? ws.warehouseId;
        final expInfo =
            expiryByProdWh['${p.id}__${ws.warehouseId}'] ?? expiryByProd[p.id];
        rows.add(
          InventoryStockRow(
            rowKey: '${p.id}__${ws.warehouseId}',
            product: p,
            productId: p.id,
            code: p.itemCode,
            barcode: primaryBarcode,
            name: p.nameAr,
            sectorName: sectorName,
            departmentName: departmentName,
            groupName: groupName,
            merchandisePath: breadcrumb,
            warehouseId: ws.warehouseId,
            warehouseName: whName,
            supplierId: supId,
            supplierName: primarySupName,
            unitName: unitName,
            quantity: ws.currentQty,
            minStock: ws.minStock,
            criticalStock: ws.criticalStock,
            averageCost: p.averageCost,
            lastNetCost: p.lastNetCost,
            sellingPrice: base.salePrice,
            promoPrice: promoPrice,
            promoCampaignName: promoCampaignName,
            promoEndDate: promoEndDate,
            activePromoCampaignCount: activePromoCount,
            activePromoCampaignSummaries: activePromoSummaries,
            expiryDate: expInfo?.expiry,
            batchNumber: expInfo?.batch,
          ),
        );
      }
    } else {
      final totalQty = p.warehouseStocks.fold<double>(
        0.0,
        (s, w) => s + w.currentQty,
      );
      final totalMin = p.warehouseStocks.fold<double>(
        0.0,
        (s, w) => s + w.minStock,
      );
      final totalCrit = p.warehouseStocks.fold<double>(
        0.0,
        (s, w) => s + w.criticalStock,
      );
      final expInfo = expiryByProd[p.id];
      rows.add(
        InventoryStockRow(
          rowKey: '${p.id}__all',
          product: p,
          productId: p.id,
          code: p.itemCode,
          barcode: primaryBarcode,
          name: p.nameAr,
          sectorName: sectorName,
          departmentName: departmentName,
          groupName: groupName,
          merchandisePath: breadcrumb,
          warehouseId: null,
          warehouseName: p.warehouseStocks.length > 1
              ? 'كل المخازن (${p.warehouseStocks.length})'
              : (p.warehouseStocks.isEmpty
                  ? 'غير محدد'
                  : (whById[p.warehouseStocks.first.warehouseId]?.name ??
                      p.warehouseStocks.first.warehouseId)),
          supplierId: supId,
          supplierName: primarySupName,
          unitName: unitName,
          quantity: totalQty,
          minStock: totalMin,
          criticalStock: totalCrit,
          averageCost: p.averageCost,
          lastNetCost: p.lastNetCost,
          sellingPrice: base.salePrice,
          promoPrice: promoPrice,
          promoCampaignName: promoCampaignName,
          promoEndDate: promoEndDate,
          activePromoCampaignCount: activePromoCount,
          activePromoCampaignSummaries: activePromoSummaries,
          expiryDate: expInfo?.expiry,
          batchNumber: expInfo?.batch,
        ),
      );
    }
  }
  return List.unmodifiable(rows);
});

/// Filtered, sorted, and optionally grouped result consumed synchronously by
/// the UI data grid, PDF exporter, and Excel exporter.
final inventoryStockFilteredResultProvider =
    Provider<WatadReportResult<InventoryStockRow>>((ref) {
  final raw = ref.watch(inventoryStockRowsRawProvider);
  final state = ref.watch(inventoryStockReportProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);

  final filtered = InventoryStockReportEngine.filterRows(
    rows: raw,
    filter: state,
    resolver: resolver,
  );

  return WatadReportEngine.process<InventoryStockRow>(
    rows: filtered,
    visibleColumns: state.visibleColumns,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
    groupByKey: state.groupBy.key,
    groupTitleResolver: (row, key) {
      return switch (InventoryStockGroupBy.fromKey(key)) {
        InventoryStockGroupBy.none => '',
        InventoryStockGroupBy.warehouse => row.warehouseName,
        InventoryStockGroupBy.sector => row.sectorName,
        InventoryStockGroupBy.department => row.departmentName,
        InventoryStockGroupBy.group => row.groupName,
        InventoryStockGroupBy.supplier => row.supplierName,
        InventoryStockGroupBy.stockStatus => row.healthLabel.labelAr,
      };
    },
  );
});

/// Top summary KPIs derived strictly from [inventoryStockFilteredResultProvider].
final inventoryStockKpiProvider = Provider<InventoryStockKpis>((ref) {
  final rows = ref.watch(inventoryStockFilteredResultProvider).flatRows;
  final distinctProductIds = <String>{};
  final promoProductIds = <String>{};
  var totalUnits = 0.0;
  var totalCost = 0.0;
  var totalSell = 0.0;
  var nearExpiry = 0;

  for (final r in rows) {
    distinctProductIds.add(r.productId);
    totalUnits += r.quantity;
    totalCost += r.totalCostValue;
    totalSell += r.totalSellingValue;
    if (r.hasActivePromo) promoProductIds.add(r.productId);
    final offerDays = r.daysUntilOfferEndAt();
    if (offerDays != null && offerDays <= 3) nearExpiry++;
  }

  return InventoryStockKpis(
    distinctSkusCount: distinctProductIds.length,
    totalUnitsInStock: totalUnits,
    totalCostValuation: totalCost,
    totalSellingValuation: totalSell,
    activePromosCount: promoProductIds.length,
    nearExpiryOrExpiredCount: nearExpiry,
  );
});
