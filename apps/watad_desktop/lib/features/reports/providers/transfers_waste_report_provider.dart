import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../inventory_ops/models/inventory_ops_models.dart';
import '../../inventory_ops/providers/inventory_ops_providers.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../models/watad_report_preset.dart';

const String kTransfersWasteReportId = 'transfers_waste_report';

enum InventoryOpsDocKind {
  transfer('تحويل مخزني', MasterSemanticColor.indigo),
  waste('هالك وتالف', MasterSemanticColor.rose);

  const InventoryOpsDocKind(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

enum InventoryOpsGroupBy {
  none('بدون تجميع', 'none'),
  reason('حسب سبب الهالك', 'reason'),
  destinationWarehouse('حسب المخزن المستلم', 'destinationWarehouse'),
  sourceWarehouse('حسب المخزن المرسل/المتأثر', 'sourceWarehouse'),
  department('حسب القسم', 'department'),
  docKind('حسب نوع العملية', 'docKind');

  const InventoryOpsGroupBy(this.labelAr, this.key);
  final String labelAr;
  final String key;

  static InventoryOpsGroupBy fromKey(String? key) {
    for (final v in values) {
      if (v.key == key) return v;
    }
    return InventoryOpsGroupBy.none;
  }
}

/// Normalized flattened row unifying posted Warehouse Transfers (`TRN...`)
/// and posted Waste Adjustments (`WST...`).
@immutable
class InventoryOpsReportRow {
  const InventoryOpsReportRow({
    required this.rowKey,
    required this.docKind,
    required this.docId,
    required this.docCode,
    required this.docDate,
    required this.productId,
    required this.productCategoryId,
    required this.productCode,
    required this.barcode,
    required this.productName,
    required this.sectorName,
    required this.departmentName,
    required this.groupName,
    required this.merchandisePath,
    required this.sourceOrAffectedWarehouseId,
    required this.sourceOrAffectedWarehouseName,
    this.destinationWarehouseId,
    this.destinationWarehouseName,
    this.wasteReason,
    required this.wasteReasonLabel,
    required this.unitName,
    required this.quantity,
    required this.unitCost,
    required this.totalCostValue,
    required this.actorName,
    this.notes = '',
  });

  final String rowKey;
  final InventoryOpsDocKind docKind;
  final String docId;
  final String docCode;
  final DateTime docDate;
  final String productId;
  final String? productCategoryId;
  final String productCode;
  final String barcode;
  final String productName;
  final String sectorName;
  final String departmentName;
  final String groupName;
  final String merchandisePath;
  final String sourceOrAffectedWarehouseId;
  final String sourceOrAffectedWarehouseName;
  final String? destinationWarehouseId;
  final String? destinationWarehouseName;
  final WasteReason? wasteReason;
  final String wasteReasonLabel;
  final String unitName;
  final double quantity;
  final double unitCost;
  final double totalCostValue;
  final String actorName;
  final String notes;
}

@immutable
class TransfersWasteKpis {
  const TransfersWasteKpis({
    required this.totalRows,
    required this.transferredQty,
    required this.transferredCost,
    required this.wastedQty,
    required this.wastedCostLoss,
  });

  final int totalRows;
  final double transferredQty;
  final double transferredCost;
  final double wastedQty;
  final double wastedCostLoss;
}

String _fmtTWQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtTWMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtTWDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final List<WatadReportColumn<InventoryOpsReportRow>> transfersWasteColumns = [
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'docKind',
    label: 'نوع العملية',
    category: WatadReportColumnCategory.identity,
    width: 118,
    alignment: TextAlign.center,
    stringValue: (r) => r.docKind.labelAr,
    cellBuilder: (ctx, r, col) {
      final pal = r.docKind.colorKey.resolve(ctx.watadColors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.docKind.labelAr,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'docCode',
    label: 'رقم المستند',
    category: WatadReportColumnCategory.identity,
    width: 128,
    isNumeric: true,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.docCode,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'docDate',
    label: 'التاريخ',
    category: WatadReportColumnCategory.identity,
    width: 100,
    isNumeric: true,
    stringValue: (r) => _fmtTWDate(r.docDate),
    numericValue: (r) => r.docDate.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'productCode',
    label: 'كود الصنف',
    category: WatadReportColumnCategory.identity,
    width: 92,
    isNumeric: true,
    stringValue: (r) => r.productCode,
    numericValue: (r) => double.tryParse(r.productCode),
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'barcode',
    label: 'الباركود',
    category: WatadReportColumnCategory.identity,
    width: 124,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.barcode.isEmpty ? '—' : r.barcode,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'productName',
    label: 'اسم الصنف',
    category: WatadReportColumnCategory.identity,
    width: 215,
    stringValue: (r) => r.productName,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'merchandisePath',
    label: 'القطاع / القسم / المجموعة',
    category: WatadReportColumnCategory.identity,
    width: 195,
    defaultVisible: false,
    stringValue: (r) => r.merchandisePath,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'sourceOrAffectedWarehouseName',
    label: 'المخزن المرسل / المتأثر',
    category: WatadReportColumnCategory.stock,
    width: 165,
    stringValue: (r) => r.sourceOrAffectedWarehouseName,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'destinationWarehouseName',
    label: 'المخزن المستلم',
    category: WatadReportColumnCategory.stock,
    width: 155,
    stringValue: (r) => r.destinationWarehouseName ?? '—',
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'wasteReasonLabel',
    label: 'سبب الهالك',
    category: WatadReportColumnCategory.stock,
    width: 155,
    alignment: TextAlign.center,
    stringValue: (r) => r.wasteReasonLabel,
    cellBuilder: (ctx, r, col) {
      if (r.wasteReason == null) {
        return Text(
          '—',
          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: ctx.watadColors.textMuted,
              ),
        );
      }
      final pal = r.wasteReason!.colorKey.resolve(ctx.watadColors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.wasteReasonLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'unitName',
    label: 'الوحدة',
    category: WatadReportColumnCategory.stock,
    width: 78,
    alignment: TextAlign.center,
    defaultVisible: false,
    stringValue: (r) => r.unitName,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'quantity',
    label: 'الكمية',
    category: WatadReportColumnCategory.stock,
    width: 90,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtTWQty(r.quantity),
    numericValue: (r) => r.quantity,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'unitCost',
    label: 'تكلفة الوحدة',
    category: WatadReportColumnCategory.pricingCost,
    width: 112,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    stringValue: (r) => _fmtTWMoney(r.unitCost),
    numericValue: (r) => r.unitCost,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'totalCostValue',
    label: 'إجمالي القيمة / الخسارة',
    category: WatadReportColumnCategory.valuationProfit,
    width: 142,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtTWMoney(r.totalCostValue),
    numericValue: (r) => r.totalCostValue,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'actorName',
    label: 'المنفذ / المعتمد',
    category: WatadReportColumnCategory.identity,
    width: 135,
    defaultVisible: false,
    stringValue: (r) => r.actorName,
  ),
  WatadReportColumn<InventoryOpsReportRow>(
    id: 'notes',
    label: 'ملاحظات',
    category: WatadReportColumnCategory.identity,
    width: 190,
    defaultVisible: false,
    stringValue: (r) => r.notes.isEmpty ? '—' : r.notes,
  ),
];

@immutable
class TransfersWasteReportState {
  const TransfersWasteReportState({
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.docKindFilter,
    this.warehouseId,
    this.wasteReasonFilter,
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.groupBy = InventoryOpsGroupBy.none,
    this.sortColumnId = 'docDate',
    this.sortAscending = false,
    this.visibleColumnIds = const [
      'docKind',
      'docCode',
      'docDate',
      'productCode',
      'productName',
      'sourceOrAffectedWarehouseName',
      'destinationWarehouseName',
      'wasteReasonLabel',
      'quantity',
      'unitCost',
      'totalCostValue',
    ],
    this.activePresetId = 'preset_tw_all',
  });

  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final InventoryOpsDocKind? docKindFilter;
  final String? warehouseId;
  final WasteReason? wasteReasonFilter;
  final MerchandiseFilterSelection merchandiseFilter;
  final InventoryOpsGroupBy groupBy;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  List<WatadReportColumn<InventoryOpsReportRow>> get visibleColumns {
    final byId = {for (final c in transfersWasteColumns) c.id: c};
    return [
      for (final id in visibleColumnIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (startDate != null || endDate != null) c++;
    if (docKindFilter != null) c++;
    if (warehouseId != null) c++;
    if (wasteReasonFilter != null) c++;
    if (!merchandiseFilter.isEmpty) c++;
    if (groupBy != InventoryOpsGroupBy.none) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  TransfersWasteReportState copyWith({
    String? searchQuery,
    DateTime? startDate,
    bool clearStart = false,
    DateTime? endDate,
    bool clearEnd = false,
    InventoryOpsDocKind? docKindFilter,
    bool clearDocKind = false,
    String? warehouseId,
    bool clearWarehouse = false,
    WasteReason? wasteReasonFilter,
    bool clearWasteReason = false,
    MerchandiseFilterSelection? merchandiseFilter,
    InventoryOpsGroupBy? groupBy,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return TransfersWasteReportState(
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStart ? null : (startDate ?? this.startDate),
      endDate: clearEnd ? null : (endDate ?? this.endDate),
      docKindFilter:
          clearDocKind ? null : (docKindFilter ?? this.docKindFilter),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      wasteReasonFilter: clearWasteReason
          ? null
          : (wasteReasonFilter ?? this.wasteReasonFilter),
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

/// Pure flattening and filtering engine for Transfers & Waste Report.
abstract final class TransfersWasteReportEngine {
  static List<InventoryOpsReportRow> flatten({
    required List<WarehouseTransfer> transfers,
    required List<WasteAdjustment> wastes,
    required List<WatadProduct> products,
    required MerchandiseHierarchyResolver resolver,
  }) {
    final prodById = {for (final p in products) p.id: p};
    final out = <InventoryOpsReportRow>[];

    for (final trn in transfers) {
      if (trn.status != WarehouseTransferStatus.posted) continue;
      final actor = trn.postedBy ?? trn.createdBy;
      for (final line in trn.lines) {
        final p = prodById[line.productId];
        final path = resolver.resolvePath(p?.categoryId);
        out.add(
          InventoryOpsReportRow(
            rowKey: 'tw_trn_${trn.id}_${line.id}',
            docKind: InventoryOpsDocKind.transfer,
            docId: trn.id,
            docCode: trn.code,
            docDate: trn.transferDate,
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
            sourceOrAffectedWarehouseId: trn.sourceWarehouseId,
            sourceOrAffectedWarehouseName: trn.sourceWarehouseName,
            destinationWarehouseId: trn.destinationWarehouseId,
            destinationWarehouseName: trn.destinationWarehouseName,
            wasteReason: null,
            wasteReasonLabel: '—',
            unitName: line.unitName,
            quantity: line.quantity,
            unitCost: line.unitCostSnapshot,
            totalCostValue: line.lineCostTotal,
            actorName: actor,
            notes: line.lineNotes ?? trn.notes ?? '',
          ),
        );
      }
    }

    for (final wst in wastes) {
      if (wst.status != WasteAdjustmentStatus.posted) continue;
      final actor = wst.postedBy ?? wst.createdBy;
      for (final line in wst.lines) {
        final p = prodById[line.productId];
        final path = resolver.resolvePath(p?.categoryId);
        out.add(
          InventoryOpsReportRow(
            rowKey: 'tw_wst_${wst.id}_${line.id}',
            docKind: InventoryOpsDocKind.waste,
            docId: wst.id,
            docCode: wst.code,
            docDate: wst.adjustmentDate,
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
            sourceOrAffectedWarehouseId: wst.warehouseId,
            sourceOrAffectedWarehouseName: wst.warehouseName,
            destinationWarehouseId: null,
            destinationWarehouseName: null,
            wasteReason: line.reason,
            wasteReasonLabel: line.reason.arabicLabel,
            unitName: line.unitName,
            quantity: line.quantity,
            unitCost: line.unitCostSnapshot,
            totalCostValue: line.lineCostTotal,
            actorName: actor,
            notes: line.lineNotes ?? wst.notes ?? '',
          ),
        );
      }
    }
    return out;
  }

  static List<InventoryOpsReportRow> filterRows({
    required List<InventoryOpsReportRow> rows,
    required TransfersWasteReportState filter,
    required MerchandiseHierarchyResolver resolver,
  }) {
    final q = filter.searchQuery.trim().toLowerCase();
    return rows.where((r) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        r.docDate,
        startDate: filter.startDate,
        endDate: filter.endDate,
      )) {
        return false;
      }
      if (filter.docKindFilter != null && r.docKind != filter.docKindFilter) {
        return false;
      }
      if (filter.warehouseId != null &&
          r.sourceOrAffectedWarehouseId != filter.warehouseId &&
          r.destinationWarehouseId != filter.warehouseId) {
        return false;
      }
      if (filter.wasteReasonFilter != null &&
          r.wasteReason != filter.wasteReasonFilter) {
        return false;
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
        final hit = r.docCode.toLowerCase().contains(q) ||
            r.productCode.toLowerCase().contains(q) ||
            r.productName.toLowerCase().contains(q) ||
            r.barcode.toLowerCase().contains(q) ||
            r.sourceOrAffectedWarehouseName.toLowerCase().contains(q) ||
            (r.destinationWarehouseName ?? '').toLowerCase().contains(q) ||
            r.wasteReasonLabel.toLowerCase().contains(q) ||
            r.notes.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList(growable: false);
  }
}

class TransfersWasteReportNotifier extends Notifier<TransfersWasteReportState> {
  @override
  TransfersWasteReportState build() => const TransfersWasteReportState();

  void setSearchQuery(String v) => state = state.copyWith(searchQuery: v);

  void setDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      startDate: start,
      clearStart: start == null,
      endDate: end,
      clearEnd: end == null,
    );
  }

  void setDocKindFilter(InventoryOpsDocKind? k) =>
      state = state.copyWith(docKindFilter: k, clearDocKind: k == null);

  void setWarehouseId(String? whId) =>
      state = state.copyWith(warehouseId: whId, clearWarehouse: whId == null);

  void setWasteReasonFilter(WasteReason? r) => state = state.copyWith(
        wasteReasonFilter: r,
        clearWasteReason: r == null,
      );

  void setMerchandiseFilter(MerchandiseFilterSelection sel) =>
      state = state.copyWith(merchandiseFilter: sel);

  void setGroupBy(InventoryOpsGroupBy g) =>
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
    final kind = switch (preset.id) {
      'preset_tw_waste_reason' || 'preset_tw_waste_dept' =>
        InventoryOpsDocKind.waste,
      'preset_tw_transfers_dest' => InventoryOpsDocKind.transfer,
      _ => null,
    };
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      groupBy: InventoryOpsGroupBy.fromKey(preset.groupByKey),
      docKindFilter: kind,
      clearDocKind: kind == null,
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
      clearDocKind: true,
      clearWarehouse: true,
      clearWasteReason: true,
      merchandiseFilter: const MerchandiseFilterSelection(),
      groupBy: InventoryOpsGroupBy.none,
    );
  }
}

final transfersWasteReportProvider =
    NotifierProvider<TransfersWasteReportNotifier, TransfersWasteReportState>(
  TransfersWasteReportNotifier.new,
);

final transfersWasteRawRowsProvider =
    Provider<List<InventoryOpsReportRow>>((ref) {
  final transfers = ref.watch(warehouseTransfersProvider);
  final wastes = ref.watch(wasteAdjustmentsProvider);
  final products = ref.watch(productsProvider).products;
  final resolver = ref.watch(merchandiseHierarchyProvider);

  return TransfersWasteReportEngine.flatten(
    transfers: transfers,
    wastes: wastes,
    products: products,
    resolver: resolver,
  );
});

final transfersWasteFilteredResultProvider =
    Provider<WatadReportResult<InventoryOpsReportRow>>((ref) {
  final raw = ref.watch(transfersWasteRawRowsProvider);
  final state = ref.watch(transfersWasteReportProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);

  final filtered = TransfersWasteReportEngine.filterRows(
    rows: raw,
    filter: state,
    resolver: resolver,
  );

  return WatadReportEngine.process<InventoryOpsReportRow>(
    rows: filtered,
    visibleColumns: state.visibleColumns,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
    groupByKey: state.groupBy.key,
    groupTitleResolver: (r, key) => switch (InventoryOpsGroupBy.fromKey(key)) {
      InventoryOpsGroupBy.none => '',
      InventoryOpsGroupBy.reason => r.wasteReasonLabel,
      InventoryOpsGroupBy.destinationWarehouse =>
        r.destinationWarehouseName ?? 'بدون مستلم',
      InventoryOpsGroupBy.sourceWarehouse => r.sourceOrAffectedWarehouseName,
      InventoryOpsGroupBy.department => r.departmentName,
      InventoryOpsGroupBy.docKind => r.docKind.labelAr,
    },
  );
});

final transfersWasteKpiProvider = Provider<TransfersWasteKpis>((ref) {
  final rows = ref.watch(transfersWasteFilteredResultProvider).flatRows;
  var trnQty = 0.0;
  var trnCost = 0.0;
  var wstQty = 0.0;
  var wstLoss = 0.0;
  for (final r in rows) {
    if (r.docKind == InventoryOpsDocKind.transfer) {
      trnQty += r.quantity;
      trnCost += r.totalCostValue;
    } else {
      wstQty += r.quantity;
      wstLoss += r.totalCostValue;
    }
  }
  return TransfersWasteKpis(
    totalRows: rows.length,
    transferredQty: trnQty,
    transferredCost: trnCost,
    wastedQty: wstQty,
    wastedCostLoss: wstLoss,
  );
});
