import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../master_data/models/master_data_models.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../partners/providers/partners_provider.dart';
import '../../pos/models/pos_models.dart';
import '../../pos/providers/pos_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../models/watad_report_preset.dart';

const String kStockVelocityReportId = 'stock_movement_velocity_report';

enum StockVelocityLookback {
  days7(7, 'آخر 7 أيام'),
  days30(30, 'آخر 30 يوماً'),
  days60(60, 'آخر 60 يوماً'),
  days90(90, 'آخر 90 يوماً'),
  custom(0, 'نطاق مخصص');

  const StockVelocityLookback(this.days, this.labelAr);
  final int days;
  final String labelAr;
}

enum StockVelocityClass {
  fast('سريع الحركة', MasterSemanticColor.emerald),
  medium('متوسط الحركة', MasterSemanticColor.blue),
  slow('بطيء الحركة', MasterSemanticColor.amber),
  dead('راكد تماماً', MasterSemanticColor.rose),
  outOfStockMoving('نافد وعليه سحب', MasterSemanticColor.indigo);

  const StockVelocityClass(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

enum StockVelocityGroupBy {
  none('بدون تجميع', 'none'),
  velocityClass('حسب تصنيف الحركة', 'velocityClass'),
  department('حسب القسم', 'department');

  const StockVelocityGroupBy(this.labelAr, this.key);
  final String labelAr;
  final String key;

  static StockVelocityGroupBy fromKey(String? key) {
    for (final v in values) {
      if (v.key == key) return v;
    }
    return StockVelocityGroupBy.none;
  }
}

@immutable
class StockVelocityRow {
  const StockVelocityRow({
    required this.productId,
    required this.code,
    required this.barcode,
    required this.name,
    required this.sectorName,
    required this.departmentName,
    required this.groupName,
    required this.merchandisePath,
    required this.unitName,
    required this.currentStock,
    required this.averageCost,
    required this.sellingPrice,
    required this.stockCostValue,
    required this.netUnitsSold,
    required this.netSalesRevenue,
    required this.dailyVelocity,
    this.daysOfCover,
    required this.turnoverRatio,
    this.lastSoldDate,
    required this.hasActivePromo,
    required this.velocityClass,
    required this.product,
  });

  final String productId;
  final String code;
  final String barcode;
  final String name;
  final String sectorName;
  final String departmentName;
  final String groupName;
  final String merchandisePath;
  final String unitName;
  final double currentStock;
  final double averageCost;
  final double sellingPrice;
  final double stockCostValue;
  final double netUnitsSold;
  final double netSalesRevenue;
  final double dailyVelocity;
  final double? daysOfCover;
  final double turnoverRatio;
  final DateTime? lastSoldDate;
  final bool hasActivePromo;
  final StockVelocityClass velocityClass;
  final WatadProduct product;
}

@immutable
class StockVelocityKpis {
  const StockVelocityKpis({
    required this.totalSkusAnalyzed,
    required this.fastCount,
    required this.slowCount,
    required this.deadCount,
    required this.deadAndSlowCapitalTiedUp,
    required this.outOfStockMovingCount,
  });

  final int totalSkusAnalyzed;
  final int fastCount;
  final int slowCount;
  final int deadCount;
  final double deadAndSlowCapitalTiedUp;
  final int outOfStockMovingCount;
}

String _fmtVQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtVMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

final List<WatadReportColumn<StockVelocityRow>> stockVelocityColumns = [
  WatadReportColumn<StockVelocityRow>(
    id: 'code',
    label: 'كود الصنف',
    category: WatadReportColumnCategory.identity,
    width: 90,
    isNumeric: true,
    stringValue: (r) => r.code,
    numericValue: (r) => double.tryParse(r.code),
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'barcode',
    label: 'الباركود',
    category: WatadReportColumnCategory.identity,
    width: 118,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.barcode.isEmpty ? '—' : r.barcode,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'name',
    label: 'اسم الصنف',
    category: WatadReportColumnCategory.identity,
    width: 220,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.name,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'departmentName',
    label: 'القسم',
    category: WatadReportColumnCategory.identity,
    width: 145,
    defaultVisible: false,
    stringValue: (r) => r.departmentName,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'velocityClass',
    label: 'تصنيف الحركة',
    category: WatadReportColumnCategory.stock,
    width: 126,
    alignment: TextAlign.center,
    stringValue: (r) => r.velocityClass.labelAr,
    cellBuilder: (ctx, r, col) {
      final pal = r.velocityClass.colorKey.resolve(ctx.watadColors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.velocityClass.labelAr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'currentStock',
    label: 'الرصيد الحالي',
    category: WatadReportColumnCategory.stock,
    width: 98,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtVQty(r.currentStock),
    numericValue: (r) => r.currentStock,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'stockCostValue',
    label: 'رأس المال المجمد',
    category: WatadReportColumnCategory.valuationProfit,
    width: 135,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtVMoney(r.stockCostValue),
    numericValue: (r) => r.stockCostValue,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'netUnitsSold',
    label: 'صافي المباع',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtVQty(r.netUnitsSold),
    numericValue: (r) => r.netUnitsSold,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'netSalesRevenue',
    label: 'إيراد المبيعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 126,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtVMoney(r.netSalesRevenue),
    numericValue: (r) => r.netSalesRevenue,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'dailyVelocity',
    label: 'معدل السحب اليومي',
    category: WatadReportColumnCategory.stock,
    width: 112,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => WatadProduct.formatNumber(r.dailyVelocity, decimals: 2),
    numericValue: (r) => r.dailyVelocity,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'daysOfCover',
    label: 'كفاية المخزون (يوم)',
    category: WatadReportColumnCategory.stock,
    width: 124,
    alignment: TextAlign.center,
    isNumeric: true,
    stringValue: (r) => r.daysOfCover == null
        ? 'لا يوجد سحب'
        : '${WatadProduct.formatNumber(r.daysOfCover!, decimals: 1)} يوم',
    numericValue: (r) => r.daysOfCover,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'turnoverRatio',
    label: 'معدل الدوران',
    category: WatadReportColumnCategory.pricingCost,
    width: 98,
    alignment: TextAlign.end,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) =>
        '${WatadProduct.formatNumber(r.turnoverRatio, decimals: 2)}x',
    numericValue: (r) => r.turnoverRatio,
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'lastSoldDate',
    label: 'آخر بيع',
    category: WatadReportColumnCategory.identity,
    width: 102,
    alignment: TextAlign.center,
    isNumeric: true,
    stringValue: (r) => r.lastSoldDate == null
        ? 'لم يُبع'
        : WatadReportDateRangeHelper.formatYmd(r.lastSoldDate!),
    numericValue: (r) => r.lastSoldDate?.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<StockVelocityRow>(
    id: 'hasActivePromo',
    label: 'عليه عرض',
    category: WatadReportColumnCategory.expiryPromo,
    width: 88,
    alignment: TextAlign.center,
    defaultVisible: false,
    stringValue: (r) => r.hasActivePromo ? 'نعم' : 'لا',
  ),
];

@immutable
class StockVelocityReportState {
  const StockVelocityReportState({
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.warehouseId,
    this.supplierId,
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.classFilter,
    this.selectedClasses = const {},
    this.groupBy = StockVelocityGroupBy.none,
    this.sortColumnId = 'stockCostValue',
    this.sortAscending = false,
    this.visibleColumnIds = const [
      'code',
      'name',
      'velocityClass',
      'currentStock',
      'stockCostValue',
      'netUnitsSold',
      'netSalesRevenue',
      'dailyVelocity',
      'daysOfCover',
      'lastSoldDate',
    ],
    this.activePresetId = 'preset_vel_all',
  });

  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? warehouseId;
  final String? supplierId;
  final MerchandiseFilterSelection merchandiseFilter;
  final StockVelocityClass? classFilter;
  final Set<StockVelocityClass> selectedClasses;
  final StockVelocityGroupBy groupBy;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  List<WatadReportColumn<StockVelocityRow>> get visibleColumns {
    final byId = {for (final c in stockVelocityColumns) c.id: c};
    return [
      for (final id in visibleColumnIds)
        if (byId.containsKey(id)) byId[id]!,
    ];
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (startDate != null || endDate != null) c++;
    if (warehouseId != null) c++;
    if (supplierId != null) c++;
    if (!merchandiseFilter.isEmpty) c++;
    if (classFilter != null || selectedClasses.isNotEmpty) c++;
    if (groupBy != StockVelocityGroupBy.none) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  StockVelocityReportState copyWith({
    String? searchQuery,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? warehouseId,
    bool clearWarehouse = false,
    String? supplierId,
    bool clearSupplier = false,
    MerchandiseFilterSelection? merchandiseFilter,
    StockVelocityClass? classFilter,
    bool clearClassFilter = false,
    Set<StockVelocityClass>? selectedClasses,
    StockVelocityGroupBy? groupBy,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return StockVelocityReportState(
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      merchandiseFilter: merchandiseFilter ?? this.merchandiseFilter,
      classFilter: clearClassFilter ? null : (classFilter ?? this.classFilter),
      selectedClasses: selectedClasses ?? this.selectedClasses,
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

/// Deterministic velocity, days-of-cover, and dead/slow/medium/fast classifier.
abstract final class StockVelocityEngine {
  static List<StockVelocityRow> analyze({
    required List<WatadProduct> products,
    required List<PosTransaction> transactions,
    required MerchandiseHierarchyResolver resolver,
    required List<WatadUnit> units,
    required Set<String> activeOfferProductIds,
    String? warehouseId,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? now,
  }) {
    final periodDays = WatadReportDateRangeHelper.computePeriodDays(
      startDate: startDate,
      endDate: endDate,
      now: now,
    );
    final unitById = {for (final u in units) u.id: u.nameAr};

    final netQtySoldByProd = <String, double>{};
    final netRevByProd = <String, double>{};
    final lastSoldByProd = <String, DateTime>{};

    for (final tx in transactions) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        tx.timestamp,
        startDate: startDate,
        endDate: endDate,
      )) {
        continue;
      }
      if (warehouseId != null && tx.warehouseId != warehouseId) continue;

      final sign = tx.mode == PosMode.sale ? 1.0 : -1.0;
      for (final l in tx.lines) {
        final pieces = l.qty * l.conversionFactor;
        final allocDisc = tx.subtotal > 0
            ? tx.discountAmount * (l.netLineTotal / tx.subtotal)
            : 0.0;
        final netAmt = math.max(0.0, l.netLineTotal - allocDisc);

        netQtySoldByProd[l.productId] =
            (netQtySoldByProd[l.productId] ?? 0.0) + (sign * pieces);
        netRevByProd[l.productId] =
            (netRevByProd[l.productId] ?? 0.0) + (sign * netAmt);

        if (tx.mode == PosMode.sale) {
          final prev = lastSoldByProd[l.productId];
          if (prev == null || tx.timestamp.isAfter(prev)) {
            lastSoldByProd[l.productId] = tx.timestamp;
          }
        }
      }
    }

    final rawMetrics = <({
      WatadProduct prod,
      ResolvedMerchandisePath path,
      double stock,
      double netSold,
      double netRev,
      double dailyVel,
      double? daysCover,
      double turnover,
      DateTime? lastSold,
    })>[];

    final positiveVelocities = <double>[];

    for (final p in products) {
      final path = resolver.resolvePath(p.categoryId);
      final stock = warehouseId == null
          ? p.totalStock
          : p.warehouseStocks
              .where((w) => w.warehouseId == warehouseId)
              .fold<double>(0.0, (s, w) => s + w.currentQty);

      final netSold = netQtySoldByProd[p.id] ?? 0.0;
      final netRev = netRevByProd[p.id] ?? 0.0;
      final dailyVel = netSold <= 0 ? 0.0 : netSold / periodDays;
      final daysCover =
          dailyVel > 0 && stock > 0 ? stock / dailyVel : null;
      final turnover = stock > 0
          ? netSold / stock
          : (netSold > 0 ? netSold : 0.0);

      if (stock > 0 && dailyVel > 0) {
        positiveVelocities.add(dailyVel);
      }

      rawMetrics.add((
        prod: p,
        path: path,
        stock: stock,
        netSold: netSold,
        netRev: netRev,
        dailyVel: dailyVel,
        daysCover: daysCover,
        turnover: turnover,
        lastSold: lastSoldByProd[p.id],
      ));
    }

    positiveVelocities.sort();
    double? topQuartileCutoff;
    double? bottomQuartileCutoff;
    if (positiveVelocities.length >= 2) {
      final topIdx =
          ((positiveVelocities.length * 0.75).floor())
              .clamp(0, positiveVelocities.length - 1);
      topQuartileCutoff = positiveVelocities[topIdx];
      if (positiveVelocities.length >= 4) {
        final botIdx =
            ((positiveVelocities.length * 0.25).ceil() - 1)
                .clamp(0, positiveVelocities.length - 1);
        bottomQuartileCutoff = positiveVelocities[botIdx];
      }
    }

    StockVelocityClass classify({
      required double stock,
      required double netSold,
      required double dailyVel,
      required double? daysCover,
    }) {
      if (stock <= 0 && netSold > 0) {
        return StockVelocityClass.outOfStockMoving;
      }
      if (netSold <= 0) {
        return StockVelocityClass.dead;
      }
      if (daysCover != null && daysCover <= 10.0) {
        return StockVelocityClass.fast;
      }
      if (daysCover != null && daysCover > 45.0) {
        return StockVelocityClass.slow;
      }
      if (topQuartileCutoff != null && dailyVel >= topQuartileCutoff) {
        return StockVelocityClass.fast;
      }
      if (bottomQuartileCutoff != null && dailyVel <= bottomQuartileCutoff) {
        return StockVelocityClass.slow;
      }
      return StockVelocityClass.medium;
    }

    return [
      for (final m in rawMetrics)
        () {
          final p = m.prod;
          final base = p.baseUnit;
          final barcode = base.barcodes.isNotEmpty
              ? base.barcodes.first.barcode
              : (p.pluCode ?? '');
          final cls = classify(
            stock: m.stock,
            netSold: m.netSold,
            dailyVel: m.dailyVel,
            daysCover: m.daysCover,
          );
          return StockVelocityRow(
            productId: p.id,
            code: p.itemCode,
            barcode: barcode,
            name: p.nameAr,
            sectorName: m.path.sector?.nameAr ?? 'غير مصنف',
            departmentName: m.path.department?.nameAr ?? '—',
            groupName: m.path.group?.nameAr ?? '—',
            merchandisePath: m.path.fullBreadcrumb.isEmpty
                ? 'غير مصنف'
                : m.path.fullBreadcrumb,
            unitName: unitById[base.unitId] ?? 'قطعة',
            currentStock: m.stock,
            averageCost: p.averageCost,
            sellingPrice: base.salePrice,
            stockCostValue: math.max(0.0, m.stock) * p.averageCost,
            netUnitsSold: m.netSold,
            netSalesRevenue: m.netRev,
            dailyVelocity: m.dailyVel,
            daysOfCover: m.daysCover,
            turnoverRatio: m.turnover,
            lastSoldDate: m.lastSold,
            hasActivePromo:
                activeOfferProductIds.contains(p.id) || p.isPromoActive(base),
            velocityClass: cls,
            product: p,
          );
        }(),
    ];
  }

  static List<StockVelocityRow> filterRows({
    required List<StockVelocityRow> rows,
    required StockVelocityReportState filter,
    required MerchandiseHierarchyResolver resolver,
    String? supplierNameFilter,
  }) {
    final q = filter.searchQuery.trim().toLowerCase();
    return [
      for (final r in rows)
        if (_matches(r, filter, resolver, q, supplierNameFilter)) r,
    ];
  }

  static bool _matches(
    StockVelocityRow r,
    StockVelocityReportState f,
    MerchandiseHierarchyResolver resolver,
    String q,
    String? supplierNameFilter,
  ) {
    if (supplierNameFilter != null && supplierNameFilter.isNotEmpty) {
      if (r.product.primarySupplierName.trim().toLowerCase() !=
          supplierNameFilter.trim().toLowerCase()) {
        return false;
      }
    }
    if (!f.merchandiseFilter.isEmpty) {
      if (!resolver.matchesFilter(
        productCategoryId: r.product.categoryId,
        sectorId: f.merchandiseFilter.sectorId,
        departmentId: f.merchandiseFilter.departmentId,
        groupId: f.merchandiseFilter.groupId,
      )) {
        return false;
      }
    }
    if (f.classFilter != null && r.velocityClass != f.classFilter) {
      return false;
    }
    if (f.selectedClasses.isNotEmpty &&
        !f.selectedClasses.contains(r.velocityClass)) {
      return false;
    }
    if (q.isNotEmpty) {
      final hit = r.name.toLowerCase().contains(q) ||
          r.code.toLowerCase().contains(q) ||
          r.barcode.toLowerCase().contains(q) ||
          r.departmentName.toLowerCase().contains(q);
      if (!hit) return false;
    }
    return true;
  }

  static StockVelocityKpis computeKpis(List<StockVelocityRow> rows) {
    var fast = 0;
    var slow = 0;
    var dead = 0;
    var oos = 0;
    var deadSlowCapital = 0.0;

    for (final r in rows) {
      switch (r.velocityClass) {
        case StockVelocityClass.fast:
          fast++;
        case StockVelocityClass.medium:
          break;
        case StockVelocityClass.slow:
          slow++;
          deadSlowCapital += r.stockCostValue;
        case StockVelocityClass.dead:
          dead++;
          deadSlowCapital += r.stockCostValue;
        case StockVelocityClass.outOfStockMoving:
          oos++;
      }
    }

    return StockVelocityKpis(
      totalSkusAnalyzed: rows.length,
      fastCount: fast,
      slowCount: slow,
      deadCount: dead,
      deadAndSlowCapitalTiedUp: deadSlowCapital,
      outOfStockMovingCount: oos,
    );
  }
}

class StockVelocityReportNotifier extends Notifier<StockVelocityReportState> {
  @override
  StockVelocityReportState build() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return StockVelocityReportState(
      startDate: today.subtract(const Duration(days: 29)),
      endDate: today,
    );
  }

  void setSearchQuery(String v) => state = state.copyWith(searchQuery: v);

  void setDateRange(DateTime? start, DateTime? end) => state = state.copyWith(
        startDate: start,
        clearStartDate: start == null,
        endDate: end,
        clearEndDate: end == null,
      );

  void setWarehouseId(String? id) => state =
      state.copyWith(warehouseId: id, clearWarehouse: id == null);

  void setSupplierId(String? id) => state =
      state.copyWith(supplierId: id, clearSupplier: id == null);

  void setMerchandiseFilter(MerchandiseFilterSelection sel) =>
      state = state.copyWith(merchandiseFilter: sel);

  void setClassFilter(StockVelocityClass? c) => state = state.copyWith(
        classFilter: c,
        clearClassFilter: c == null,
        selectedClasses: const {},
        clearActivePreset: true,
      );

  void toggleClassFilter(StockVelocityClass c) {
    final next = Set<StockVelocityClass>.from(state.selectedClasses);
    if (next.contains(c)) {
      next.remove(c);
    } else {
      next.add(c);
    }
    state = state.copyWith(selectedClasses: next, clearActivePreset: true);
  }

  void clearClassFilters() => state =
      state.copyWith(selectedClasses: const {}, clearActivePreset: true);

  void setGroupBy(StockVelocityGroupBy g) =>
      state = state.copyWith(groupBy: g, clearActivePreset: true);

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
    final nextClasses = switch (preset.id) {
      'preset_vel_dead_clearance' => {
          StockVelocityClass.dead,
          StockVelocityClass.slow,
        },
      'preset_vel_fast_movers' => {
          StockVelocityClass.fast,
          StockVelocityClass.outOfStockMoving,
        },
      'preset_vel_all' => <StockVelocityClass>{},
      _ => state.selectedClasses,
    };
    state = state.copyWith(
      selectedClasses: nextClasses,
      clearClassFilter: true,
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      groupBy: StockVelocityGroupBy.fromKey(preset.groupByKey),
      sortColumnId: preset.sortColumnId,
      clearSortColumn: preset.sortColumnId == null,
      sortAscending: preset.sortAscending,
      activePresetId: preset.id,
    );
  }

  void resetFilters() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    state = state.copyWith(
      searchQuery: '',
      startDate: today.subtract(const Duration(days: 29)),
      endDate: today,
      clearWarehouse: true,
      clearSupplier: true,
      merchandiseFilter: const MerchandiseFilterSelection(),
      clearClassFilter: true,
      selectedClasses: const {},
      groupBy: StockVelocityGroupBy.none,
    );
  }
}

final stockVelocityReportProvider = NotifierProvider<
    StockVelocityReportNotifier, StockVelocityReportState>(
  StockVelocityReportNotifier.new,
);

final stockVelocityRawProvider = Provider<List<StockVelocityRow>>((ref) {
  final products = ref.watch(productsProvider).products;
  final txs = ref.watch(posTransactionsProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);
  final units = ref.watch(unitsProvider);
  final offerIds = ref.watch(activeProductOffersProvider).keys.toSet();
  final state = ref.watch(stockVelocityReportProvider);

  return StockVelocityEngine.analyze(
    products: products,
    transactions: txs,
    resolver: resolver,
    units: units,
    activeOfferProductIds: offerIds,
    warehouseId: state.warehouseId,
    startDate: state.startDate,
    endDate: state.endDate,
  );
});

final stockVelocityResultProvider =
    Provider<WatadReportResult<StockVelocityRow>>((ref) {
  final raw = ref.watch(stockVelocityRawProvider);
  final state = ref.watch(stockVelocityReportProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);
  final partners = ref.watch(partnersProvider);

  String? supplierName;
  if (state.supplierId != null) {
    for (final p in partners) {
      if (p.id == state.supplierId) {
        supplierName = p.nameAr;
        break;
      }
    }
  }

  final filtered = StockVelocityEngine.filterRows(
    rows: raw,
    filter: state,
    resolver: resolver,
    supplierNameFilter: supplierName,
  );

  return WatadReportEngine.process<StockVelocityRow>(
    rows: filtered,
    visibleColumns: state.visibleColumns,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
    groupByKey: state.groupBy.key,
    groupTitleResolver: (row, key) {
      return switch (StockVelocityGroupBy.fromKey(key)) {
        StockVelocityGroupBy.none => '',
        StockVelocityGroupBy.velocityClass => row.velocityClass.labelAr,
        StockVelocityGroupBy.department => row.departmentName,
      };
    },
  );
});

final stockVelocityKpiProvider = Provider<StockVelocityKpis>((ref) {
  final rows = ref.watch(stockVelocityResultProvider).flatRows;
  return StockVelocityEngine.computeKpis(rows);
});
