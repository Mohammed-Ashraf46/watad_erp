import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../inventory_ops/models/stocktake_models.dart';
import '../../inventory_ops/providers/stocktakes_provider.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../models/watad_report_preset.dart';

const String kStocktakeVarianceReportId = 'stocktake_variance_report';

enum StocktakeVarianceTypeFilter {
  all('الكل'),
  variancesOnly('فروقات فقط'),
  shortageOnly('عجز فقط'),
  surplusOnly('زيادة فقط'),
  matchedOnly('مطابق فقط');

  const StocktakeVarianceTypeFilter(this.labelAr);
  final String labelAr;
}

enum StocktakeVarianceGroupBy {
  none('بدون تجميع', 'none'),
  warehouse('حسب المخزن', 'warehouse'),
  department('حسب القسم', 'department'),
  varianceStatus('حسب نوع الفرق', 'varianceStatus'),
  sessionCode('حسب جلسة الجرد', 'sessionCode');

  const StocktakeVarianceGroupBy(this.labelAr, this.key);
  final String labelAr;
  final String key;

  static StocktakeVarianceGroupBy fromKey(String? key) {
    for (final v in values) {
      if (v.key == key) return v;
    }
    return StocktakeVarianceGroupBy.none;
  }
}

/// Flattened posted stocktake line row for the Stocktake Variance Report.
@immutable
class StocktakeVarianceReportRow {
  const StocktakeVarianceReportRow({
    required this.rowKey,
    required this.sessionId,
    required this.sessionCode,
    required this.sessionDate,
    required this.warehouseId,
    required this.warehouseName,
    required this.productId,
    required this.productCategoryId,
    required this.productCode,
    required this.barcode,
    required this.productName,
    required this.sectorName,
    required this.departmentName,
    required this.groupName,
    required this.merchandisePath,
    required this.unitName,
    required this.systemQty,
    required this.countedQty,
    required this.varianceQty,
    required this.varianceStatusLabel,
    required this.unitCost,
    required this.varianceCostValue,
    required this.postedBy,
    this.notes = '',
  });

  final String rowKey;
  final String sessionId;
  final String sessionCode;
  final DateTime sessionDate;
  final String warehouseId;
  final String warehouseName;
  final String productId;
  final String? productCategoryId;
  final String productCode;
  final String barcode;
  final String productName;
  final String sectorName;
  final String departmentName;
  final String groupName;
  final String merchandisePath;
  final String unitName;
  final double systemQty;
  final double countedQty;
  final double varianceQty;
  final String varianceStatusLabel;
  final double unitCost;
  final double varianceCostValue;
  final String postedBy;
  final String notes;

  bool get isShortage => varianceQty < -0.0001;
  bool get isSurplus => varianceQty > 0.0001;
  bool get isMatched => varianceQty.abs() <= 0.0001;
}

@immutable
class StocktakeVarianceKpis {
  const StocktakeVarianceKpis({
    required this.totalLines,
    required this.shortageCount,
    required this.surplusCount,
    required this.shortageCostTotal,
    required this.surplusCostTotal,
    required this.netVarianceCostTotal,
  });

  final int totalLines;
  final int shortageCount;
  final int surplusCount;
  final double shortageCostTotal;
  final double surplusCostTotal;
  final double netVarianceCostTotal;
}

String _fmtSvQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtSvMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtSvDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final List<WatadReportColumn<StocktakeVarianceReportRow>>
    stocktakeVarianceColumns = [
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'sessionCode',
    label: 'رقم الجلسة',
    category: WatadReportColumnCategory.identity,
    width: 126,
    isNumeric: true,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.sessionCode,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'sessionDate',
    label: 'التاريخ',
    category: WatadReportColumnCategory.identity,
    width: 98,
    isNumeric: true,
    stringValue: (r) => _fmtSvDate(r.sessionDate),
    numericValue: (r) => r.sessionDate.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'warehouseName',
    label: 'المخزن',
    category: WatadReportColumnCategory.stock,
    width: 155,
    stringValue: (r) => r.warehouseName,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'productCode',
    label: 'كود الصنف',
    category: WatadReportColumnCategory.identity,
    width: 90,
    isNumeric: true,
    stringValue: (r) => r.productCode,
    numericValue: (r) => double.tryParse(r.productCode),
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'barcode',
    label: 'الباركود',
    category: WatadReportColumnCategory.identity,
    width: 120,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.barcode.isEmpty ? '—' : r.barcode,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'productName',
    label: 'اسم الصنف',
    category: WatadReportColumnCategory.identity,
    width: 215,
    stringValue: (r) => r.productName,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'merchandisePath',
    label: 'القطاع / القسم / المجموعة',
    category: WatadReportColumnCategory.identity,
    width: 190,
    defaultVisible: false,
    stringValue: (r) => r.merchandisePath,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'unitName',
    label: 'الوحدة',
    category: WatadReportColumnCategory.stock,
    width: 74,
    alignment: TextAlign.center,
    defaultVisible: false,
    stringValue: (r) => r.unitName,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'systemQty',
    label: 'الرصيد الدفتري',
    category: WatadReportColumnCategory.stock,
    width: 102,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSvQty(r.systemQty),
    numericValue: (r) => r.systemQty,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'countedQty',
    label: 'العد الفعلي',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSvQty(r.countedQty),
    numericValue: (r) => r.countedQty,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'varianceQty',
    label: 'كمية الفرق',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) =>
        r.varianceQty > 0 ? '+${_fmtSvQty(r.varianceQty)}' : _fmtSvQty(r.varianceQty),
    numericValue: (r) => r.varianceQty,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final pal = r.isShortage
          ? colors.rose
          : (r.isSurplus ? colors.blue : colors.emerald);
      return Text(
        r.varianceQty > 0
            ? '+${_fmtSvQty(r.varianceQty)}'
            : _fmtSvQty(r.varianceQty),
        style: ctx.tabularStyle(
          Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'varianceStatusLabel',
    label: 'الحالة',
    category: WatadReportColumnCategory.stock,
    width: 90,
    alignment: TextAlign.center,
    stringValue: (r) => r.varianceStatusLabel,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final pal = r.isShortage
          ? colors.rose
          : (r.isSurplus ? colors.blue : colors.emerald);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.varianceStatusLabel,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'unitCost',
    label: 'تكلفة الوحدة',
    category: WatadReportColumnCategory.pricingCost,
    width: 106,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    stringValue: (r) => _fmtSvMoney(r.unitCost),
    numericValue: (r) => r.unitCost,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'varianceCostValue',
    label: 'قيمة الفرق',
    category: WatadReportColumnCategory.valuationProfit,
    width: 124,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSvMoney(r.varianceCostValue),
    numericValue: (r) => r.varianceCostValue,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final pal = r.isShortage
          ? colors.rose
          : (r.isSurplus ? colors.blue : colors.emerald);
      return Text(
        _fmtSvMoney(r.varianceCostValue),
        style: ctx.tabularStyle(
          Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'postedBy',
    label: 'المعتمد',
    category: WatadReportColumnCategory.identity,
    width: 125,
    defaultVisible: false,
    stringValue: (r) => r.postedBy,
  ),
  WatadReportColumn<StocktakeVarianceReportRow>(
    id: 'notes',
    label: 'ملاحظات',
    category: WatadReportColumnCategory.identity,
    width: 185,
    defaultVisible: false,
    stringValue: (r) => r.notes.isEmpty ? '—' : r.notes,
  ),
];

@immutable
class StocktakeVarianceReportState {
  const StocktakeVarianceReportState({
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.warehouseId,
    this.varianceFilter = StocktakeVarianceTypeFilter.variancesOnly,
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.groupBy = StocktakeVarianceGroupBy.none,
    this.sortColumnId = 'varianceCostValue',
    this.sortAscending = true,
    this.visibleColumnIds = const [
      'sessionCode',
      'sessionDate',
      'warehouseName',
      'productCode',
      'productName',
      'systemQty',
      'countedQty',
      'varianceQty',
      'varianceStatusLabel',
      'unitCost',
      'varianceCostValue',
    ],
    this.activePresetId = 'preset_stk_all',
  });

  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? warehouseId;
  final StocktakeVarianceTypeFilter varianceFilter;
  final MerchandiseFilterSelection merchandiseFilter;
  final StocktakeVarianceGroupBy groupBy;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  List<WatadReportColumn<StocktakeVarianceReportRow>> get visibleColumns {
    final byId = {for (final c in stocktakeVarianceColumns) c.id: c};
    return [
      for (final id in visibleColumnIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (startDate != null || endDate != null) c++;
    if (warehouseId != null) c++;
    if (varianceFilter != StocktakeVarianceTypeFilter.variancesOnly) c++;
    if (!merchandiseFilter.isEmpty) c++;
    if (groupBy != StocktakeVarianceGroupBy.none) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  StocktakeVarianceReportState copyWith({
    String? searchQuery,
    DateTime? startDate,
    bool clearStart = false,
    DateTime? endDate,
    bool clearEnd = false,
    String? warehouseId,
    bool clearWarehouse = false,
    StocktakeVarianceTypeFilter? varianceFilter,
    MerchandiseFilterSelection? merchandiseFilter,
    StocktakeVarianceGroupBy? groupBy,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return StocktakeVarianceReportState(
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStart ? null : (startDate ?? this.startDate),
      endDate: clearEnd ? null : (endDate ?? this.endDate),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      varianceFilter: varianceFilter ?? this.varianceFilter,
      merchandiseFilter: merchandiseFilter ?? this.merchandiseFilter,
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

/// Pure flattening and filtering engine for Stocktake Variance Report.
abstract final class StocktakeVarianceReportEngine {
  static List<StocktakeVarianceReportRow> flatten({
    required List<StocktakeSession> sessions,
    required List<WatadProduct> products,
    required MerchandiseHierarchyResolver resolver,
  }) {
    final prodById = {for (final p in products) p.id: p};
    final out = <StocktakeVarianceReportRow>[];

    for (final s in sessions) {
      if (s.status != StocktakeStatus.posted) continue;
      final actor = s.postedBy ?? s.createdBy;
      for (final line in s.lines) {
        if (!line.isCounted) continue;
        final p = prodById[line.productId];
        final path = resolver.resolvePath(p?.categoryId);
        final v = line.varianceQty;
        final statusLabel =
            line.hasShortage ? 'عجز' : (line.hasSurplus ? 'زيادة' : 'مطابق');

        out.add(
          StocktakeVarianceReportRow(
            rowKey: 'sv_${s.id}_${line.id}',
            sessionId: s.id,
            sessionCode: s.code,
            sessionDate: s.sessionDate,
            warehouseId: s.warehouseId,
            warehouseName: s.warehouseName,
            productId: line.productId,
            productCategoryId: p?.categoryId,
            productCode: line.productCode,
            barcode: line.barcode,
            productName: line.productName,
            sectorName: path.sector?.nameAr ?? 'غير مصنف',
            departmentName: path.department?.nameAr ?? '—',
            groupName: path.group?.nameAr ?? '—',
            merchandisePath:
                path.fullBreadcrumb.isEmpty ? 'غير مصنف' : path.fullBreadcrumb,
            unitName: line.unitName,
            systemQty: line.systemQtySnapshot,
            countedQty: line.countedQty,
            varianceQty: v,
            varianceStatusLabel: statusLabel,
            unitCost: line.unitCostSnapshot,
            varianceCostValue: line.varianceCostValue,
            postedBy: actor,
            notes: line.lineNotes ?? s.notes ?? '',
          ),
        );
      }
    }
    return out;
  }

  static List<StocktakeVarianceReportRow> filterRows({
    required List<StocktakeVarianceReportRow> rows,
    required StocktakeVarianceReportState filter,
    required MerchandiseHierarchyResolver resolver,
  }) {
    final q = filter.searchQuery.trim().toLowerCase();
    return rows.where((r) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        r.sessionDate,
        startDate: filter.startDate,
        endDate: filter.endDate,
      )) {
        return false;
      }
      if (filter.warehouseId != null && r.warehouseId != filter.warehouseId) {
        return false;
      }
      switch (filter.varianceFilter) {
        case StocktakeVarianceTypeFilter.all:
          break;
        case StocktakeVarianceTypeFilter.variancesOnly:
          if (r.isMatched) return false;
        case StocktakeVarianceTypeFilter.shortageOnly:
          if (!r.isShortage) return false;
        case StocktakeVarianceTypeFilter.surplusOnly:
          if (!r.isSurplus) return false;
        case StocktakeVarianceTypeFilter.matchedOnly:
          if (!r.isMatched) return false;
      }
      if (!filter.merchandiseFilter.isEmpty &&
          !resolver.matchesFilter(
            productCategoryId: r.productCategoryId,
            sectorId: filter.merchandiseFilter.sectorId,
            departmentId: filter.merchandiseFilter.departmentId,
            groupId: filter.merchandiseFilter.groupId,
          )) {
        return false;
      }
      if (q.isNotEmpty) {
        final hit = r.sessionCode.toLowerCase().contains(q) ||
            r.productCode.toLowerCase().contains(q) ||
            r.productName.toLowerCase().contains(q) ||
            r.barcode.toLowerCase().contains(q) ||
            r.warehouseName.toLowerCase().contains(q) ||
            r.notes.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList(growable: false);
  }
}

class StocktakeVarianceReportNotifier
    extends Notifier<StocktakeVarianceReportState> {
  @override
  StocktakeVarianceReportState build() => const StocktakeVarianceReportState();

  void setSearchQuery(String v) => state = state.copyWith(searchQuery: v);

  void setDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      startDate: start,
      clearStart: start == null,
      endDate: end,
      clearEnd: end == null,
    );
  }

  void setWarehouseId(String? whId) =>
      state = state.copyWith(warehouseId: whId, clearWarehouse: whId == null);

  void setVarianceFilter(StocktakeVarianceTypeFilter f) =>
      state = state.copyWith(varianceFilter: f);

  void setMerchandiseFilter(MerchandiseFilterSelection sel) =>
      state = state.copyWith(merchandiseFilter: sel);

  void setGroupBy(StocktakeVarianceGroupBy g) =>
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
    final vFilter = switch (preset.id) {
      'preset_stk_shortages' => StocktakeVarianceTypeFilter.shortageOnly,
      'preset_stk_surpluses' => StocktakeVarianceTypeFilter.surplusOnly,
      _ => StocktakeVarianceTypeFilter.variancesOnly,
    };
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      groupBy: StocktakeVarianceGroupBy.fromKey(preset.groupByKey),
      varianceFilter: vFilter,
      sortColumnId: preset.sortColumnId,
      clearSortColumn: preset.sortColumnId == null,
      sortAscending: preset.sortAscending,
      activePresetId: preset.id,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearStart: true,
      clearEnd: true,
      clearWarehouse: true,
      varianceFilter: StocktakeVarianceTypeFilter.variancesOnly,
      merchandiseFilter: const MerchandiseFilterSelection(),
      groupBy: StocktakeVarianceGroupBy.none,
    );
  }
}

final stocktakeVarianceReportProvider = NotifierProvider<
    StocktakeVarianceReportNotifier, StocktakeVarianceReportState>(
  StocktakeVarianceReportNotifier.new,
);

final stocktakeVarianceRawRowsProvider =
    Provider<List<StocktakeVarianceReportRow>>((ref) {
  final sessions = ref.watch(stocktakesProvider);
  final products = ref.watch(productsProvider).products;
  final resolver = ref.watch(merchandiseHierarchyProvider);

  return StocktakeVarianceReportEngine.flatten(
    sessions: sessions,
    products: products,
    resolver: resolver,
  );
});

final stocktakeVarianceFilteredResultProvider =
    Provider<WatadReportResult<StocktakeVarianceReportRow>>((ref) {
  final raw = ref.watch(stocktakeVarianceRawRowsProvider);
  final state = ref.watch(stocktakeVarianceReportProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);

  final filtered = StocktakeVarianceReportEngine.filterRows(
    rows: raw,
    filter: state,
    resolver: resolver,
  );

  return WatadReportEngine.process<StocktakeVarianceReportRow>(
    rows: filtered,
    visibleColumns: state.visibleColumns,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
    groupByKey: state.groupBy.key,
    groupTitleResolver: (r, key) =>
        switch (StocktakeVarianceGroupBy.fromKey(key)) {
      StocktakeVarianceGroupBy.none => '',
      StocktakeVarianceGroupBy.warehouse => r.warehouseName,
      StocktakeVarianceGroupBy.department => r.departmentName,
      StocktakeVarianceGroupBy.varianceStatus => r.varianceStatusLabel,
      StocktakeVarianceGroupBy.sessionCode => r.sessionCode,
    },
  );
});

final stocktakeVarianceKpiProvider = Provider<StocktakeVarianceKpis>((ref) {
  final rows = ref.watch(stocktakeVarianceFilteredResultProvider).flatRows;
  var shortages = 0;
  var surpluses = 0;
  var shortCost = 0.0;
  var surpCost = 0.0;
  for (final r in rows) {
    if (r.isShortage) {
      shortages++;
      shortCost += r.varianceCostValue.abs();
    } else if (r.isSurplus) {
      surpluses++;
      surpCost += r.varianceCostValue;
    }
  }
  return StocktakeVarianceKpis(
    totalLines: rows.length,
    shortageCount: shortages,
    surplusCount: surpluses,
    shortageCostTotal: shortCost,
    surplusCostTotal: surpCost,
    netVarianceCostTotal: surpCost - shortCost,
  );
});
