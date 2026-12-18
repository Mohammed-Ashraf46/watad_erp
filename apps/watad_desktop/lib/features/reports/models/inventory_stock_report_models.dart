import 'package:flutter/foundation.dart';

import '../../master_data/models/master_data_models.dart';
import '../../products/models/product_models.dart';

/// Filter options for inventory balance condition.
enum InventoryStockStatusFilter {
  all('الكل'),
  positive('رصيد موجب (> 0)'),
  low('نواقص (أقل من الحد الأدنى)'),
  critical('رصيد حرج'),
  zero('رصيد صفري (= 0)'),
  negative('رصيد سالب (< 0)');

  const InventoryStockStatusFilter(this.labelAr);
  final String labelAr;
}

/// Filter options for promotional offer expiry window (`تاريخ انتهاء العرض`).
enum InventoryOfferExpiryFilter {
  all('الكل'),
  activeOffer('عليه عرض نشط'),
  within3Days('ينتهي خلال 3 أيام'),
  within7Days('ينتهي خلال 7 أيام'),
  within30Days('ينتهي خلال 30 يوماً'),
  withoutOffer('بدون عرض');

  const InventoryOfferExpiryFilter(this.labelAr);
  final String labelAr;
}

/// Supported grouping axes for [InventoryStockReportScreen].
enum InventoryStockGroupBy {
  none('بدون تجميع', 'none'),
  warehouse('حسب المخزن', 'warehouse'),
  sector('حسب القطاع', 'sector'),
  department('حسب القسم', 'department'),
  group('حسب المجموعة', 'group'),
  supplier('حسب المورد', 'supplier'),
  stockStatus('حسب حالة الرصيد', 'stockStatus');

  const InventoryStockGroupBy(this.labelAr, this.key);
  final String labelAr;
  final String key;

  static InventoryStockGroupBy fromKey(String? key) {
    for (final v in values) {
      if (v.key == key) return v;
    }
    return InventoryStockGroupBy.none;
  }
}

/// Computed stock health indicator per row.
enum InventoryStockHealthLabel {
  normal('متوفر', MasterSemanticColor.emerald),
  low('منخفض', MasterSemanticColor.amber),
  critical('حرج', MasterSemanticColor.rose),
  zero('نافد', MasterSemanticColor.rose),
  negative('سالب', MasterSemanticColor.rose);

  const InventoryStockHealthLabel(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Normalized flat report row representing either a per-warehouse stock line
/// or a consolidated product line across all warehouses.
@immutable
class InventoryStockRow {
  const InventoryStockRow({
    required this.rowKey,
    required this.product,
    required this.productId,
    required this.code,
    required this.barcode,
    required this.name,
    required this.sectorName,
    required this.departmentName,
    required this.groupName,
    required this.merchandisePath,
    this.warehouseId,
    required this.warehouseName,
    this.supplierId,
    required this.supplierName,
    required this.unitName,
    required this.quantity,
    required this.minStock,
    required this.criticalStock,
    required this.averageCost,
    required this.lastNetCost,
    required this.sellingPrice,
    this.promoPrice,
    this.promoCampaignName,
    this.promoEndDate,
    this.activePromoCampaignCount = 0,
    this.activePromoCampaignSummaries = const [],
    this.expiryDate,
    this.batchNumber,
  });

  final String rowKey;
  final WatadProduct product;
  final String productId;
  final String code;
  final String barcode;
  final String name;
  final String sectorName;
  final String departmentName;
  final String groupName;
  final String merchandisePath;
  final String? warehouseId;
  final String warehouseName;
  final String? supplierId;
  final String supplierName;
  final String unitName;
  final double quantity;
  final double minStock;
  final double criticalStock;
  final double averageCost;
  final double lastNetCost;
  final double sellingPrice;
  final double? promoPrice;
  final String? promoCampaignName;
  final DateTime? promoEndDate;
  final int activePromoCampaignCount;
  final List<String> activePromoCampaignSummaries;
  final DateTime? expiryDate;
  final String? batchNumber;

  /// Farthest active magazine offer end date (`تاريخ انتهاء العرض`).
  DateTime? get offerEndDate => promoEndDate;

  bool get hasActivePromo => promoPrice != null && promoPrice! > 0;

  double get effectiveSellingPrice => hasActivePromo ? promoPrice! : sellingPrice;

  double get totalCostValue => quantity * averageCost;

  double get totalSellingValue => quantity * sellingPrice;

  double get expectedProfit => (sellingPrice - averageCost) * quantity;

  double get profitMarginPercent => sellingPrice <= 0
      ? 0.0
      : ((sellingPrice - averageCost) / sellingPrice) * 100.0;

  InventoryStockHealthLabel get healthLabel {
    if (quantity < 0) return InventoryStockHealthLabel.negative;
    if (quantity == 0) return InventoryStockHealthLabel.zero;
    if (criticalStock > 0 && quantity <= criticalStock) {
      return InventoryStockHealthLabel.critical;
    }
    if (minStock > 0 && quantity <= minStock) {
      return InventoryStockHealthLabel.low;
    }
    return InventoryStockHealthLabel.normal;
  }

  /// Calendar days remaining until [offerEndDate] (negative if already ended).
  int? daysUntilOfferEndAt([DateTime? now]) {
    final end = offerEndDate;
    if (end == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final exp = DateTime(end.year, end.month, end.day);
    return exp.difference(today).inDays;
  }

  /// Calendar days remaining until batch [expiryDate] (negative if already expired).
  int? daysUntilExpiryAt([DateTime? now]) {
    if (expiryDate == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final exp = DateTime(expiryDate!.year, expiryDate!.month, expiryDate!.day);
    return exp.difference(today).inDays;
  }
}

/// Top summary KPIs computed from the active filtered rows.
@immutable
class InventoryStockKpis {
  const InventoryStockKpis({
    required this.distinctSkusCount,
    required this.totalUnitsInStock,
    required this.totalCostValuation,
    required this.totalSellingValuation,
    required this.activePromosCount,
    required this.nearExpiryOrExpiredCount,
  });

  final int distinctSkusCount;
  final double totalUnitsInStock;
  final double totalCostValuation;
  final double totalSellingValuation;
  final int activePromosCount;
  final int nearExpiryOrExpiredCount;
}
