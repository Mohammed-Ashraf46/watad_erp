import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../partners/models/partner_models.dart';
import '../../partners/providers/partner_groups_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/models/purchase_order_models.dart';
import '../../purchasing/models/purchase_return_models.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../purchasing/providers/purchase_orders_provider.dart';
import '../../purchasing/providers/purchase_returns_provider.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../models/watad_report_preset.dart';

const String kSupplierPerformanceReportId = 'supplier_performance_report';

enum SupplierPerformanceGroupBy {
  none('بدون تجميع', 'none'),
  supplierGroup('حسب مجموعة الموردين', 'supplierGroup');

  const SupplierPerformanceGroupBy(this.labelAr, this.key);
  final String labelAr;
  final String key;

  static SupplierPerformanceGroupBy fromKey(String? key) {
    for (final v in values) {
      if (v.key == key) return v;
    }
    return SupplierPerformanceGroupBy.none;
  }
}

@immutable
class SupplierPerformanceRow {
  const SupplierPerformanceRow({
    required this.supplierId,
    required this.supplierCode,
    required this.supplierName,
    this.supplierGroupId,
    required this.supplierGroup,
    required this.poCount,
    required this.grnCount,
    required this.totalReceivedQty,
    required this.totalRejectedQty,
    required this.rejectionRatePercent,
    required this.invoiceCount,
    required this.grossPurchases,
    required this.returnCount,
    required this.totalReturns,
    required this.returnRatePercent,
    required this.netPurchases,
    required this.paidAmount,
    required this.currentBalance,
    required this.monthlyTarget,
    required this.monthlyAchievementPercent,
    required this.monthlyRemainingToTarget,
    required this.annualTarget,
    required this.annualAchievementPercent,
    required this.annualRemainingToTarget,
    this.lastPurchaseDate,
    required this.partner,
  });

  final String supplierId;
  final String supplierCode;
  final String supplierName;
  final String? supplierGroupId;
  final String supplierGroup;
  final int poCount;
  final int grnCount;
  final double totalReceivedQty;
  final double totalRejectedQty;
  final double rejectionRatePercent;
  final int invoiceCount;
  final double grossPurchases;
  final int returnCount;
  final double totalReturns;
  final double returnRatePercent;
  final double netPurchases;
  final double paidAmount;
  final double currentBalance;
  final double monthlyTarget;
  final double monthlyAchievementPercent;
  final double monthlyRemainingToTarget;
  final double annualTarget;
  final double annualAchievementPercent;
  final double annualRemainingToTarget;
  final DateTime? lastPurchaseDate;
  final WatadPartner partner;
}

@immutable
class SupplierPerformanceKpis {
  const SupplierPerformanceKpis({
    required this.activeSuppliersCount,
    required this.totalNetPurchases,
    required this.totalReturns,
    required this.avgTargetAchievementPercent,
    required this.suppliersMeetingTargetCount,
  });

  final int activeSuppliersCount;
  final double totalNetPurchases;
  final double totalReturns;
  final double avgTargetAchievementPercent;
  final int suppliersMeetingTargetCount;
}

String _fmtSQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtSMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtSPct(double v) =>
    '${WatadProduct.formatNumber(v, decimals: 1)}%';

Widget _buildTargetPill(BuildContext context, double pct, bool hasTarget) {
  final colors = context.watadColors;
  if (!hasTarget) {
    return Text(
      '—',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: colors.textMuted,
          ),
    );
  }
  final pal = pct >= 100
      ? colors.emerald
      : (pct >= 70 ? colors.blue : colors.amber);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: pal.tintBg,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: pal.tintBorder),
    ),
    child: Text(
      _fmtSPct(pct),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.tabularStyle(
        Theme.of(context).textTheme.labelSmall?.copyWith(
              color: pal.primary,
              fontWeight: FontWeight.w800,
            ),
      ),
    ),
  );
}

final List<WatadReportColumn<SupplierPerformanceRow>> supplierPerformanceColumns =
    [
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'supplierCode',
    label: 'كود المورد',
    category: WatadReportColumnCategory.identity,
    width: 92,
    isNumeric: true,
    stringValue: (r) => r.supplierCode,
    numericValue: (r) => double.tryParse(r.supplierCode),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'supplierName',
    label: 'اسم المورد',
    category: WatadReportColumnCategory.identity,
    width: 220,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.supplierName,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'supplierGroup',
    label: 'مجموعة الموردين',
    category: WatadReportColumnCategory.identity,
    width: 150,
    defaultVisible: false,
    stringValue: (r) => r.supplierGroup,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'poCount',
    label: 'أوامر الشراء',
    category: WatadReportColumnCategory.stock,
    width: 92,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.poCount}',
    numericValue: (r) => r.poCount.toDouble(),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'grnCount',
    label: 'أذون الاستلام',
    category: WatadReportColumnCategory.stock,
    width: 95,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.grnCount}',
    numericValue: (r) => r.grnCount.toDouble(),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'totalReceivedQty',
    label: 'المستلم',
    category: WatadReportColumnCategory.stock,
    width: 95,
    alignment: TextAlign.end,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSQty(r.totalReceivedQty),
    numericValue: (r) => r.totalReceivedQty,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'totalRejectedQty',
    label: 'مرفوض بالباب',
    category: WatadReportColumnCategory.stock,
    width: 100,
    alignment: TextAlign.end,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSQty(r.totalRejectedQty),
    numericValue: (r) => r.totalRejectedQty,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'rejectionRatePercent',
    label: 'نسبة الرفض %',
    category: WatadReportColumnCategory.stock,
    width: 105,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => _fmtSPct(r.rejectionRatePercent),
    numericValue: (r) => r.rejectionRatePercent,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'invoiceCount',
    label: 'الفواتير',
    category: WatadReportColumnCategory.valuationProfit,
    width: 78,
    alignment: TextAlign.center,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.invoiceCount}',
    numericValue: (r) => r.invoiceCount.toDouble(),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'grossPurchases',
    label: 'إجمالي المشتريات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 138,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSMoney(r.grossPurchases),
    numericValue: (r) => r.grossPurchases,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'returnCount',
    label: 'عدد المرتجعات',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.returnCount}',
    numericValue: (r) => r.returnCount.toDouble(),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'totalReturns',
    label: 'قيمة المرتجعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 130,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSMoney(r.totalReturns),
    numericValue: (r) => r.totalReturns,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'returnRatePercent',
    label: 'نسبة المرتجع %',
    category: WatadReportColumnCategory.valuationProfit,
    width: 108,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => _fmtSPct(r.returnRatePercent),
    numericValue: (r) => r.returnRatePercent,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'netPurchases',
    label: 'صافي المسحوبات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 142,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSMoney(r.netPurchases),
    numericValue: (r) => r.netPurchases,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'paidAmount',
    label: 'المدفوع',
    category: WatadReportColumnCategory.valuationProfit,
    width: 125,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSMoney(r.paidAmount),
    numericValue: (r) => r.paidAmount,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'currentBalance',
    label: 'الرصيد المستحق',
    category: WatadReportColumnCategory.valuationProfit,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSMoney(r.currentBalance),
    numericValue: (r) => r.currentBalance,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'monthlyTarget',
    label: 'التارجت الشهري',
    category: WatadReportColumnCategory.pricingCost,
    width: 130,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) =>
        r.monthlyTarget > 0 ? _fmtSMoney(r.monthlyTarget) : '—',
    numericValue: (r) => r.monthlyTarget,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'monthlyAchievementPercent',
    label: 'تحقيق الشهري %',
    category: WatadReportColumnCategory.pricingCost,
    width: 112,
    alignment: TextAlign.center,
    isNumeric: true,
    isPercent: true,
    defaultVisible: false,
    stringValue: (r) => r.monthlyTarget > 0
        ? _fmtSPct(r.monthlyAchievementPercent)
        : '—',
    numericValue: (r) => r.monthlyTarget > 0 ? r.monthlyAchievementPercent : null,
    cellBuilder: (ctx, r, col) =>
        _buildTargetPill(ctx, r.monthlyAchievementPercent, r.monthlyTarget > 0),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'monthlyRemainingToTarget',
    label: 'متبقي للتارجت الشهري',
    category: WatadReportColumnCategory.pricingCost,
    width: 138,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) =>
        r.monthlyTarget > 0 ? _fmtSMoney(r.monthlyRemainingToTarget) : '—',
    numericValue: (r) =>
        r.monthlyTarget > 0 ? r.monthlyRemainingToTarget : 0.0,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'annualTarget',
    label: 'التارجت السنوي',
    category: WatadReportColumnCategory.pricingCost,
    width: 135,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => r.annualTarget > 0 ? _fmtSMoney(r.annualTarget) : '—',
    numericValue: (r) => r.annualTarget,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'annualAchievementPercent',
    label: 'تحقيق السنوي %',
    category: WatadReportColumnCategory.pricingCost,
    width: 112,
    alignment: TextAlign.center,
    isNumeric: true,
    isPercent: true,
    defaultVisible: false,
    stringValue: (r) =>
        r.annualTarget > 0 ? _fmtSPct(r.annualAchievementPercent) : '—',
    numericValue: (r) => r.annualTarget > 0 ? r.annualAchievementPercent : null,
    cellBuilder: (ctx, r, col) =>
        _buildTargetPill(ctx, r.annualAchievementPercent, r.annualTarget > 0),
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'annualRemainingToTarget',
    label: 'متبقي للتارجت السنوي',
    category: WatadReportColumnCategory.pricingCost,
    width: 140,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) =>
        r.annualTarget > 0 ? _fmtSMoney(r.annualRemainingToTarget) : '—',
    numericValue: (r) =>
        r.annualTarget > 0 ? r.annualRemainingToTarget : 0.0,
  ),
  WatadReportColumn<SupplierPerformanceRow>(
    id: 'lastPurchaseDate',
    label: 'آخر فاتورة',
    category: WatadReportColumnCategory.identity,
    width: 105,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.lastPurchaseDate == null
        ? '—'
        : WatadReportDateRangeHelper.formatYmd(r.lastPurchaseDate!),
    numericValue: (r) => r.lastPurchaseDate?.millisecondsSinceEpoch.toDouble(),
  ),
];

@immutable
class SupplierPerformanceReportState {
  const SupplierPerformanceReportState({
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.supplierId,
    this.supplierGroupId,
    this.onlyWithTarget = false,
    this.onlyExceededMonthlyTarget = false,
    this.onlyWithReturnsOrRejections = false,
    this.groupBy = SupplierPerformanceGroupBy.none,
    this.sortColumnId = 'netPurchases',
    this.sortAscending = false,
    this.visibleColumnIds = const [
      'supplierCode',
      'supplierName',
      'invoiceCount',
      'grossPurchases',
      'totalReturns',
      'netPurchases',
      'paidAmount',
      'currentBalance',
    ],
    this.activePresetId = 'preset_sup_summary',
  });

  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? supplierId;
  final String? supplierGroupId;
  final bool onlyWithTarget;
  final bool onlyExceededMonthlyTarget;
  final bool onlyWithReturnsOrRejections;
  final SupplierPerformanceGroupBy groupBy;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  List<WatadReportColumn<SupplierPerformanceRow>> get visibleColumns {
    final byId = {for (final c in supplierPerformanceColumns) c.id: c};
    final out = <WatadReportColumn<SupplierPerformanceRow>>[];
    for (final id in visibleColumnIds) {
      final col = byId[id];
      if (col != null) out.add(col);
    }
    return out;
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (startDate != null || endDate != null) c++;
    if (supplierId != null) c++;
    if (supplierGroupId != null) c++;
    if (onlyWithTarget) c++;
    if (onlyExceededMonthlyTarget) c++;
    if (onlyWithReturnsOrRejections) c++;
    if (groupBy != SupplierPerformanceGroupBy.none) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  SupplierPerformanceReportState copyWith({
    String? searchQuery,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? supplierId,
    bool clearSupplier = false,
    String? supplierGroupId,
    bool clearSupplierGroup = false,
    bool? onlyWithTarget,
    bool? onlyExceededMonthlyTarget,
    bool? onlyWithReturnsOrRejections,
    SupplierPerformanceGroupBy? groupBy,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return SupplierPerformanceReportState(
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      supplierGroupId:
          clearSupplierGroup ? null : (supplierGroupId ?? this.supplierGroupId),
      onlyWithTarget: onlyWithTarget ?? this.onlyWithTarget,
      onlyExceededMonthlyTarget:
          onlyExceededMonthlyTarget ?? this.onlyExceededMonthlyTarget,
      onlyWithReturnsOrRejections:
          onlyWithReturnsOrRejections ?? this.onlyWithReturnsOrRejections,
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

/// Pure aggregation + target evaluation engine for supplier performance.
abstract final class SupplierPerformanceReportEngine {
  static List<SupplierPerformanceRow> aggregate({
    required List<WatadPartner> partners,
    required List<WatadPartnerGroup> groups,
    required List<PurchaseOrder> purchaseOrders,
    required List<GoodsReceiptNote> goodsReceipts,
    required List<PurchaseInvoice> purchaseInvoices,
    required List<PurchaseReturn> purchaseReturns,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final groupById = {for (final g in groups) g.id: g.nameAr};
    final suppliers = [
      for (final p in partners)
        if (p.isSupplier) p,
    ];

    final poCountBySup = <String, int>{};
    for (final po in purchaseOrders) {
      if (po.status == PurchaseOrderStatus.cancelled ||
          po.status == PurchaseOrderStatus.draft) {
        continue;
      }
      if (!WatadReportDateRangeHelper.matchesDateRange(
        po.orderDate,
        startDate: startDate,
        endDate: endDate,
      )) {
        continue;
      }
      poCountBySup[po.supplierId] = (poCountBySup[po.supplierId] ?? 0) + 1;
    }

    final grnCountBySup = <String, int>{};
    final recQtyBySup = <String, double>{};
    final rejQtyBySup = <String, double>{};
    for (final grn in goodsReceipts) {
      if (grn.status == GoodsReceiptStatus.draft ||
          grn.status == GoodsReceiptStatus.cancelled) {
        continue;
      }
      if (!WatadReportDateRangeHelper.matchesDateRange(
        grn.receiptDate,
        startDate: startDate,
        endDate: endDate,
      )) {
        continue;
      }
      grnCountBySup[grn.supplierId] = (grnCountBySup[grn.supplierId] ?? 0) + 1;
      recQtyBySup[grn.supplierId] =
          (recQtyBySup[grn.supplierId] ?? 0.0) + grn.totalAcceptedUnits;
      rejQtyBySup[grn.supplierId] =
          (rejQtyBySup[grn.supplierId] ?? 0.0) + grn.totalRejectedUnits;
    }

    final invCountBySup = <String, int>{};
    final grossBySup = <String, double>{};
    final paidBySup = <String, double>{};
    final lastDateBySup = <String, DateTime>{};
    for (final pi in purchaseInvoices) {
      if (pi.status != PurchaseInvoiceStatus.posted) continue;
      if (!WatadReportDateRangeHelper.matchesDateRange(
        pi.invoiceDate,
        startDate: startDate,
        endDate: endDate,
      )) {
        continue;
      }
      invCountBySup[pi.supplierId] = (invCountBySup[pi.supplierId] ?? 0) + 1;
      grossBySup[pi.supplierId] =
          (grossBySup[pi.supplierId] ?? 0.0) + pi.netTotal;
      paidBySup[pi.supplierId] =
          (paidBySup[pi.supplierId] ?? 0.0) + pi.paidAmount;
      final prev = lastDateBySup[pi.supplierId];
      if (prev == null || pi.invoiceDate.isAfter(prev)) {
        lastDateBySup[pi.supplierId] = pi.invoiceDate;
      }
    }

    final retCountBySup = <String, int>{};
    final retTotalBySup = <String, double>{};
    for (final pr in purchaseReturns) {
      if (pr.status != PurchaseReturnStatus.posted) continue;
      if (!WatadReportDateRangeHelper.matchesDateRange(
        pr.returnDate,
        startDate: startDate,
        endDate: endDate,
      )) {
        continue;
      }
      retCountBySup[pr.supplierId] = (retCountBySup[pr.supplierId] ?? 0) + 1;
      retTotalBySup[pr.supplierId] =
          (retTotalBySup[pr.supplierId] ?? 0.0) + pr.netTotal;
    }

    return [
      for (final s in suppliers)
        () {
          final poCount = poCountBySup[s.id] ?? 0;
          final grnCount = grnCountBySup[s.id] ?? 0;
          final recQty = recQtyBySup[s.id] ?? 0.0;
          final rejQty = rejQtyBySup[s.id] ?? 0.0;
          final totalInspected = recQty + rejQty;
          final rejPct =
              totalInspected <= 0 ? 0.0 : (rejQty / totalInspected) * 100.0;

          final invCount = invCountBySup[s.id] ?? 0;
          final gross = grossBySup[s.id] ?? 0.0;
          final retCount = retCountBySup[s.id] ?? 0;
          final returnsVal = retTotalBySup[s.id] ?? 0.0;
          final retPct = gross <= 0 ? 0.0 : (returnsVal / gross) * 100.0;
          final net = gross - returnsVal;
          final paid = paidBySup[s.id] ?? 0.0;

          final mTarget = s.rebateAgreement.monthlyTarget;
          final mAch = mTarget <= 0 ? 0.0 : (net / mTarget) * 100.0;
          final mRem = mTarget <= 0 ? 0.0 : math.max(0.0, mTarget - net);

          final yTarget = s.rebateAgreement.yearlyTarget;
          final yAch = yTarget <= 0 ? 0.0 : (net / yTarget) * 100.0;
          final yRem = yTarget <= 0 ? 0.0 : math.max(0.0, yTarget - net);

          return SupplierPerformanceRow(
            supplierId: s.id,
            supplierCode: s.code,
            supplierName: s.nameAr,
            supplierGroupId: s.supplierGroupId,
            supplierGroup: groupById[s.supplierGroupId] ?? 'عام / غير مصنف',
            poCount: poCount,
            grnCount: grnCount,
            totalReceivedQty: recQty,
            totalRejectedQty: rejQty,
            rejectionRatePercent: rejPct,
            invoiceCount: invCount,
            grossPurchases: gross,
            returnCount: retCount,
            totalReturns: returnsVal,
            returnRatePercent: retPct,
            netPurchases: net,
            paidAmount: paid,
            currentBalance: s.payableBalance,
            monthlyTarget: mTarget,
            monthlyAchievementPercent: mAch,
            monthlyRemainingToTarget: mRem,
            annualTarget: yTarget,
            annualAchievementPercent: yAch,
            annualRemainingToTarget: yRem,
            lastPurchaseDate: lastDateBySup[s.id],
            partner: s,
          );
        }(),
    ];
  }

  static List<SupplierPerformanceRow> filterRows({
    required List<SupplierPerformanceRow> rows,
    required SupplierPerformanceReportState filter,
  }) {
    final q = filter.searchQuery.trim().toLowerCase();
    return [
      for (final r in rows)
        if (_matches(r, filter, q)) r,
    ];
  }

  static bool _matches(
    SupplierPerformanceRow r,
    SupplierPerformanceReportState f,
    String q,
  ) {
    if (f.supplierId != null && r.supplierId != f.supplierId) return false;
    if (f.supplierGroupId != null && r.supplierGroupId != f.supplierGroupId) {
      return false;
    }
    if (f.onlyWithTarget && r.monthlyTarget <= 0 && r.annualTarget <= 0) {
      return false;
    }
    if (f.onlyExceededMonthlyTarget &&
        (r.monthlyTarget <= 0 || r.monthlyAchievementPercent < 100.0)) {
      return false;
    }
    if (f.onlyWithReturnsOrRejections &&
        r.totalReturns <= 0 &&
        r.totalRejectedQty <= 0) {
      return false;
    }
    if (q.isNotEmpty) {
      final hit = r.supplierName.toLowerCase().contains(q) ||
          r.supplierCode.toLowerCase().contains(q) ||
          r.supplierGroup.toLowerCase().contains(q);
      if (!hit) return false;
    }
    return true;
  }

  static SupplierPerformanceKpis computeKpis(
    List<SupplierPerformanceRow> rows,
  ) {
    var netSum = 0.0;
    var retSum = 0.0;
    var targetPctSum = 0.0;
    var withTargetCount = 0;
    var meetingTarget = 0;

    for (final r in rows) {
      netSum += r.netPurchases;
      retSum += r.totalReturns;
      if (r.monthlyTarget > 0) {
        withTargetCount++;
        targetPctSum += r.monthlyAchievementPercent;
        if (r.monthlyAchievementPercent >= 100.0) meetingTarget++;
      }
    }

    return SupplierPerformanceKpis(
      activeSuppliersCount: rows.length,
      totalNetPurchases: netSum,
      totalReturns: retSum,
      avgTargetAchievementPercent:
          withTargetCount == 0 ? 0.0 : targetPctSum / withTargetCount,
      suppliersMeetingTargetCount: meetingTarget,
    );
  }
}

class SupplierPerformanceReportNotifier
    extends Notifier<SupplierPerformanceReportState> {
  @override
  SupplierPerformanceReportState build() =>
      const SupplierPerformanceReportState();

  void setSearchQuery(String v) => state = state.copyWith(searchQuery: v);

  void setDateRange(DateTime? start, DateTime? end) => state = state.copyWith(
        startDate: start,
        clearStartDate: start == null,
        endDate: end,
        clearEndDate: end == null,
      );

  void setSupplierId(String? id) => state =
      state.copyWith(supplierId: id, clearSupplier: id == null);

  void setSupplierGroupId(String? id) => state = state.copyWith(
        supplierGroupId: id,
        clearSupplierGroup: id == null,
      );

  void setOnlyWithTarget(bool v) =>
      state = state.copyWith(onlyWithTarget: v);

  void setOnlyExceededMonthlyTarget(bool v) =>
      state = state.copyWith(onlyExceededMonthlyTarget: v);

  void setOnlyWithReturnsOrRejections(bool v) =>
      state = state.copyWith(onlyWithReturnsOrRejections: v);

  void setGroupBy(SupplierPerformanceGroupBy g) =>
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
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      groupBy: SupplierPerformanceGroupBy.fromKey(preset.groupByKey),
      sortColumnId: preset.sortColumnId,
      clearSortColumn: preset.sortColumnId == null,
      sortAscending: preset.sortAscending,
      activePresetId: preset.id,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearStartDate: true,
      clearEndDate: true,
      clearSupplier: true,
      clearSupplierGroup: true,
      onlyWithTarget: false,
      onlyExceededMonthlyTarget: false,
      onlyWithReturnsOrRejections: false,
      groupBy: SupplierPerformanceGroupBy.none,
    );
  }
}

final supplierPerformanceReportProvider = NotifierProvider<
    SupplierPerformanceReportNotifier, SupplierPerformanceReportState>(
  SupplierPerformanceReportNotifier.new,
);

final supplierPerformanceRawProvider =
    Provider<List<SupplierPerformanceRow>>((ref) {
  final partners = ref.watch(partnersProvider);
  final groups = ref.watch(partnerGroupsProvider);
  final pos = ref.watch(purchaseOrdersProvider.select((s) => s.orders));
  final grns = ref.watch(goodsReceiptsProvider);
  final pis = ref.watch(purchaseInvoicesProvider);
  final prs = ref.watch(purchaseReturnsProvider);
  final state = ref.watch(supplierPerformanceReportProvider);

  return SupplierPerformanceReportEngine.aggregate(
    partners: partners,
    groups: groups,
    purchaseOrders: pos,
    goodsReceipts: grns,
    purchaseInvoices: pis,
    purchaseReturns: prs,
    startDate: state.startDate,
    endDate: state.endDate,
  );
});

final supplierPerformanceResultProvider =
    Provider<WatadReportResult<SupplierPerformanceRow>>((ref) {
  final raw = ref.watch(supplierPerformanceRawProvider);
  final state = ref.watch(supplierPerformanceReportProvider);
  final filtered = SupplierPerformanceReportEngine.filterRows(
    rows: raw,
    filter: state,
  );

  return WatadReportEngine.process<SupplierPerformanceRow>(
    rows: filtered,
    visibleColumns: state.visibleColumns,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
    groupByKey: state.groupBy.key,
    groupTitleResolver: (row, key) {
      return switch (SupplierPerformanceGroupBy.fromKey(key)) {
        SupplierPerformanceGroupBy.none => '',
        SupplierPerformanceGroupBy.supplierGroup => row.supplierGroup,
      };
    },
  );
});

final supplierPerformanceKpiProvider = Provider<SupplierPerformanceKpis>((ref) {
  final rows = ref.watch(supplierPerformanceResultProvider).flatRows;
  return SupplierPerformanceReportEngine.computeKpis(rows);
});
