import 'package:flutter/foundation.dart';

import '../../master_data/models/master_data_models.dart';

/// Categorized operational inventory alert types for [AlertsCenterScreen].
enum InventoryAlertType {
  outOfStock('رصيد نافد', 'Out of Stock', MasterSemanticColor.rose),
  lowStock('قارب على النفاد', 'Low Stock', MasterSemanticColor.amber),
  batchExpired('منتهي الصلاحية', 'Batch Expired', MasterSemanticColor.rose),
  batchExpiringSoon(
    'قارب على الانتهاء',
    'Expiring Soon',
    MasterSemanticColor.amber,
  ),
  offerEndingSoon(
    'عرض ينتهي قريباً',
    'Offer Ending Soon',
    MasterSemanticColor.blue,
  );

  const InventoryAlertType(this.labelAr, this.labelEn, this.colorKey);
  final String labelAr;
  final String labelEn;
  final MasterSemanticColor colorKey;
}

/// Priority severity level for operational alerts.
enum InventoryAlertSeverity {
  critical('حرج', MasterSemanticColor.rose),
  warning('تحذير', MasterSemanticColor.amber),
  info('تنبيه', MasterSemanticColor.blue);

  const InventoryAlertSeverity(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Immutable alert record computed dynamically across live Products, GRNs & Promotions.
@immutable
class InventoryAlertItem {
  const InventoryAlertItem({
    required this.id,
    required this.alertType,
    required this.severity,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.barcode = '',
    required this.unitName,
    required this.categoryId,
    required this.merchandisePath,
    required this.warehouseId,
    required this.warehouseName,
    required this.currentStock,
    required this.minOrReorderThreshold,
    required this.suggestedReorderQty,
    required this.lastCost,
    required this.averageCost,
    this.batchNumber,
    this.expiryDate,
    this.daysToExpiryOrEnd,
    this.sourceDocCode,
    this.campaignName,
    this.supplierId,
    this.supplierCode,
    this.supplierName = 'غير محدد',
    required this.messageAr,
  });

  final String id;
  final InventoryAlertType alertType;
  final InventoryAlertSeverity severity;
  final String productId;
  final String productCode;
  final String productName;
  final String barcode;
  final String unitName;
  final String categoryId;
  final String merchandisePath;
  final String warehouseId;
  final String warehouseName;
  final double currentStock;
  final double minOrReorderThreshold;
  final double suggestedReorderQty;
  final double lastCost;
  final double averageCost;
  final String? batchNumber;
  final DateTime? expiryDate;
  final int? daysToExpiryOrEnd;
  final String? sourceDocCode;
  final String? campaignName;
  final String? supplierId;
  final String? supplierCode;
  final String supplierName;
  final String messageAr;

  bool get isStockShortage =>
      alertType == InventoryAlertType.outOfStock ||
      alertType == InventoryAlertType.lowStock;

  bool get isExpiryAlert =>
      alertType == InventoryAlertType.batchExpired ||
      alertType == InventoryAlertType.batchExpiringSoon;

  bool get canWriteOffWaste => currentStock > 0.0001;
}
