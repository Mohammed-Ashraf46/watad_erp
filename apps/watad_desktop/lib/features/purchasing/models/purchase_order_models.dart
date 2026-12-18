import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum PurchaseOrderStatus {
  draft('مسودة', 'Draft'),
  sent('مرسل للمورد', 'Sent'),
  partiallyReceived('استلام جزئي', 'Partially Received'),
  received('مكتمل الاستلام', 'Received'),
  closedShort('مغلق بعجز', 'Closed Short'),
  cancelled('ملغي', 'Cancelled');

  const PurchaseOrderStatus(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PurchaseOrderPriority {
  normal('عادي', 'Normal'),
  urgent('عاجل', 'Urgent');

  const PurchaseOrderPriority(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PurchaseOrderSource {
  manual('يدوي', 'Manual'),
  autoShortages('سحب نواقص', 'Auto Shortages'),
  duplicated('تكرار أمر', 'Duplicated');

  const PurchaseOrderSource(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum HeaderDiscountType {
  percent('%', 'نسبة مئوية'),
  fixed('ج.م', 'مبلغ ثابت');

  const HeaderDiscountType(this.symbol, this.labelAr);
  final String symbol;
  final String labelAr;
}

@immutable
class PurchaseOrderAuditEntry {
  const PurchaseOrderAuditEntry({
    required this.timestamp,
    required this.actionLabel,
    required this.actorName,
    this.note,
  });

  final DateTime timestamp;
  final String actionLabel;
  final String actorName;
  final String? note;

  PurchaseOrderAuditEntry copyWith({
    DateTime? timestamp,
    String? actionLabel,
    String? actorName,
    String? note,
  }) {
    return PurchaseOrderAuditEntry(
      timestamp: timestamp ?? this.timestamp,
      actionLabel: actionLabel ?? this.actionLabel,
      actorName: actorName ?? this.actorName,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'actionLabel': actionLabel,
        'actorName': actorName,
        'note': note,
      };

  factory PurchaseOrderAuditEntry.fromJson(Map<String, dynamic> json) {
    return PurchaseOrderAuditEntry(
      timestamp: DateTime.parse(json['timestamp'] as String),
      actionLabel: json['actionLabel'] as String,
      actorName: json['actorName'] as String,
      note: json['note'] as String?,
    );
  }
}

@immutable
class PurchaseOrderLine {
  const PurchaseOrderLine({
    required this.lineId,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.primaryBarcode,
    required this.unitId,
    required this.unitName,
    required this.conversionFactor,
    required this.orderedQty,
    this.bonusQty = 0,
    this.receivedQty = 0,
    this.receivedBonusQty = 0,
    required this.unitCost,
    this.lastNetCostSnapshot = 0,
    this.sellingPrice = 0,
    this.catalogSellingPriceSnapshot = 0,
    this.lineDiscountPercent = 0,
    this.taxPercent = 0,
    this.lineNote,
  });

  final String lineId;
  final String productId;
  final String productCode;
  final String productName;
  final String? primaryBarcode;
  final String unitId;
  final String unitName;
  final double conversionFactor;
  final double orderedQty;
  final double bonusQty;
  final double receivedQty;
  final double receivedBonusQty;
  final double unitCost;
  final double lastNetCostSnapshot;
  final double sellingPrice;
  final double catalogSellingPriceSnapshot;
  final double lineDiscountPercent;
  final double taxPercent;
  final String? lineNote;

  // Pure accounting math getters
  double get grossAmount => orderedQty * unitCost;
  double get discountAmount => grossAmount * (lineDiscountPercent / 100);
  double get taxableAmount => grossAmount - discountAmount;
  double get taxAmount => taxableAmount * (taxPercent / 100);
  double get netTotal => taxableAmount + taxAmount;

  double get totalExpectedUnits => orderedQty + bonusQty;
  double get totalReceivedUnits => receivedQty + receivedBonusQty;
  double get remainingQty => math.max(0.0, totalExpectedUnits - totalReceivedUnits);

  double get receivingProgress => totalExpectedUnits <= 0
      ? 0.0
      : (totalReceivedUnits / totalExpectedUnits).clamp(0.0, 1.0);

  double get effectiveUnitCost =>
      totalExpectedUnits <= 0 ? 0.0 : netTotal / totalExpectedUnits;

  double get effectivePieceNetCost {
    final totalPieces = totalExpectedUnits * conversionFactor;
    return totalPieces <= 0 ? 0.0 : netTotal / totalPieces;
  }

  double? get costVariancePercent {
    if (lastNetCostSnapshot <= 0) return null;
    return ((effectiveUnitCost - lastNetCostSnapshot) / lastNetCostSnapshot) *
        100;
  }

  bool get hasPriceIncrease =>
      costVariancePercent != null && costVariancePercent! > 0.5;

  double get pieceProfit => sellingPrice - effectivePieceNetCost;

  double get profitMarginPercent => sellingPrice <= 0
      ? 0.0
      : ((sellingPrice - effectivePieceNetCost) / sellingPrice) * 100;

  bool get isSellingBelowCost =>
      sellingPrice > 0 && sellingPrice <= effectivePieceNetCost;

  bool get hasSellingPriceChanged =>
      (sellingPrice - catalogSellingPriceSnapshot).abs() > 0.005;

  PurchaseOrderLine copyWith({
    String? lineId,
    String? productId,
    String? productCode,
    String? productName,
    String? primaryBarcode,
    String? unitId,
    String? unitName,
    double? conversionFactor,
    double? orderedQty,
    double? bonusQty,
    double? receivedQty,
    double? receivedBonusQty,
    double? unitCost,
    double? lastNetCostSnapshot,
    double? sellingPrice,
    double? catalogSellingPriceSnapshot,
    double? lineDiscountPercent,
    double? taxPercent,
    String? lineNote,
  }) {
    return PurchaseOrderLine(
      lineId: lineId ?? this.lineId,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      primaryBarcode: primaryBarcode ?? this.primaryBarcode,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      conversionFactor: conversionFactor ?? this.conversionFactor,
      orderedQty: orderedQty ?? this.orderedQty,
      bonusQty: bonusQty ?? this.bonusQty,
      receivedQty: receivedQty ?? this.receivedQty,
      receivedBonusQty: receivedBonusQty ?? this.receivedBonusQty,
      unitCost: unitCost ?? this.unitCost,
      lastNetCostSnapshot: lastNetCostSnapshot ?? this.lastNetCostSnapshot,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      catalogSellingPriceSnapshot:
          catalogSellingPriceSnapshot ?? this.catalogSellingPriceSnapshot,
      lineDiscountPercent: lineDiscountPercent ?? this.lineDiscountPercent,
      taxPercent: taxPercent ?? this.taxPercent,
      lineNote: lineNote ?? this.lineNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'lineId': lineId,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'primaryBarcode': primaryBarcode,
        'unitId': unitId,
        'unitName': unitName,
        'conversionFactor': conversionFactor,
        'orderedQty': orderedQty,
        'bonusQty': bonusQty,
        'receivedQty': receivedQty,
        'receivedBonusQty': receivedBonusQty,
        'unitCost': unitCost,
        'lastNetCostSnapshot': lastNetCostSnapshot,
        'sellingPrice': sellingPrice,
        'catalogSellingPriceSnapshot': catalogSellingPriceSnapshot,
        'lineDiscountPercent': lineDiscountPercent,
        'taxPercent': taxPercent,
        'lineNote': lineNote,
      };

  factory PurchaseOrderLine.fromJson(Map<String, dynamic> json) {
    return PurchaseOrderLine(
      lineId: json['lineId'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      primaryBarcode: json['primaryBarcode'] as String?,
      unitId: json['unitId'] as String,
      unitName: json['unitName'] as String,
      conversionFactor: (json['conversionFactor'] as num).toDouble(),
      orderedQty: (json['orderedQty'] as num).toDouble(),
      bonusQty: (json['bonusQty'] as num?)?.toDouble() ?? 0,
      receivedQty: (json['receivedQty'] as num?)?.toDouble() ?? 0,
      receivedBonusQty: (json['receivedBonusQty'] as num?)?.toDouble() ?? 0,
      unitCost: (json['unitCost'] as num).toDouble(),
      lastNetCostSnapshot:
          (json['lastNetCostSnapshot'] as num?)?.toDouble() ?? 0,
      sellingPrice: (json['sellingPrice'] as num?)?.toDouble() ?? 0,
      catalogSellingPriceSnapshot:
          (json['catalogSellingPriceSnapshot'] as num?)?.toDouble() ?? 0,
      lineDiscountPercent:
          (json['lineDiscountPercent'] as num?)?.toDouble() ?? 0,
      taxPercent: (json['taxPercent'] as num?)?.toDouble() ?? 0,
      lineNote: json['lineNote'] as String?,
    );
  }
}

@immutable
class PurchaseOrder {
  const PurchaseOrder({
    required this.id,
    required this.sequenceNumber,
    required this.supplierId,
    required this.supplierCodeSnapshot,
    required this.supplierNameSnapshot,
    this.repNameSnapshot = '',
    this.repPhoneSnapshot = '',
    required this.warehouseId,
    required this.warehouseNameSnapshot,
    required this.orderDate,
    this.expectedDeliveryDate,
    this.status = PurchaseOrderStatus.draft,
    this.priority = PurchaseOrderPriority.normal,
    this.source = PurchaseOrderSource.manual,
    this.headerDiscountType = HeaderDiscountType.percent,
    this.headerDiscountValue = 0,
    this.headerDiscountPercent = 0,
    this.headerDiscountFixed = 0,
    this.notes = '',
    this.paymentTermsLabel = 'آجل 15 يوم',
    this.lines = const [],
    this.auditLog = const [],
    this.createdBy = 'طارق إبراهيم',
    this.linkedInvoiceCodes = const [],
  });

  final String id;
  final int sequenceNumber;
  final String supplierId;
  final String supplierCodeSnapshot;
  final String supplierNameSnapshot;
  final String repNameSnapshot;
  final String repPhoneSnapshot;
  final String warehouseId;
  final String warehouseNameSnapshot;
  final DateTime orderDate;
  final DateTime? expectedDeliveryDate;
  final PurchaseOrderStatus status;
  final PurchaseOrderPriority priority;
  final PurchaseOrderSource source;
  final HeaderDiscountType headerDiscountType;
  final double headerDiscountValue;
  final double headerDiscountPercent;
  final double headerDiscountFixed;
  final String notes;
  final String paymentTermsLabel;
  final List<PurchaseOrderLine> lines;
  final List<PurchaseOrderAuditEntry> auditLog;
  final String createdBy;
  final List<String> linkedInvoiceCodes;

  static String formatCode(int sequenceNumber) =>
      'PO${sequenceNumber.toString().padLeft(9, '0')}';

  String get code => formatCode(sequenceNumber);

  int get linesCount => lines.length;

  double get totalOrderedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.orderedQty);

  double get totalBonusUnits => lines.fold(0.0, (sum, l) => sum + l.bonusQty);

  double get totalExpectedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.totalExpectedUnits);

  double get totalReceivedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.totalReceivedUnits);

  double get receivingProgress => totalExpectedUnits <= 0
      ? 0.0
      : (totalReceivedUnits / totalExpectedUnits).clamp(0.0, 1.0);

  double get linesGrossTotal =>
      lines.fold(0.0, (sum, l) => sum + l.grossAmount);

  double get linesDiscountTotal =>
      lines.fold(0.0, (sum, l) => sum + l.discountAmount);

  double get linesTaxTotal => lines.fold(0.0, (sum, l) => sum + l.taxAmount);

  double get linesNetSubtotal => lines.fold(0.0, (sum, l) => sum + l.netTotal);

  double get headerDiscountAmount {
    if (headerDiscountValue > 0) {
      if (headerDiscountType == HeaderDiscountType.percent) {
        final pct = headerDiscountValue.clamp(0.0, 100.0);
        return (linesNetSubtotal * (pct / 100)).clamp(0.0, linesNetSubtotal);
      }
      return headerDiscountValue.clamp(0.0, linesNetSubtotal);
    }
    final pctPart =
        linesNetSubtotal * (headerDiscountPercent.clamp(0.0, 100.0) / 100);
    return (pctPart + headerDiscountFixed).clamp(0.0, linesNetSubtotal);
  }

  double get netTotal => math.max(0.0, linesNetSubtotal - headerDiscountAmount);

  bool get isOpen =>
      status == PurchaseOrderStatus.sent ||
      status == PurchaseOrderStatus.partiallyReceived;

  bool get isEditable =>
      status == PurchaseOrderStatus.draft || status == PurchaseOrderStatus.sent;

  bool get isOverdue {
    final dueDate = expectedDeliveryDate;
    if (!isOpen || dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return due.isBefore(today);
  }

  int get overdueDays {
    final dueDate = expectedDeliveryDate;
    if (!isOverdue || dueDate == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return today.difference(due).inDays;
  }

  int get priceAlertsCount => lines.where((l) => l.hasPriceIncrease).length;

  PurchaseOrder copyWith({
    String? id,
    int? sequenceNumber,
    String? supplierId,
    String? supplierCodeSnapshot,
    String? supplierNameSnapshot,
    String? repNameSnapshot,
    String? repPhoneSnapshot,
    String? warehouseId,
    String? warehouseNameSnapshot,
    DateTime? orderDate,
    DateTime? expectedDeliveryDate,
    bool clearExpectedDeliveryDate = false,
    PurchaseOrderStatus? status,
    PurchaseOrderPriority? priority,
    PurchaseOrderSource? source,
    HeaderDiscountType? headerDiscountType,
    double? headerDiscountValue,
    double? headerDiscountPercent,
    double? headerDiscountFixed,
    String? notes,
    String? paymentTermsLabel,
    List<PurchaseOrderLine>? lines,
    List<PurchaseOrderAuditEntry>? auditLog,
    String? createdBy,
    List<String>? linkedInvoiceCodes,
  }) {
    return PurchaseOrder(
      id: id ?? this.id,
      sequenceNumber: sequenceNumber ?? this.sequenceNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierCodeSnapshot: supplierCodeSnapshot ?? this.supplierCodeSnapshot,
      supplierNameSnapshot: supplierNameSnapshot ?? this.supplierNameSnapshot,
      repNameSnapshot: repNameSnapshot ?? this.repNameSnapshot,
      repPhoneSnapshot: repPhoneSnapshot ?? this.repPhoneSnapshot,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseNameSnapshot:
          warehouseNameSnapshot ?? this.warehouseNameSnapshot,
      orderDate: orderDate ?? this.orderDate,
      expectedDeliveryDate: clearExpectedDeliveryDate
          ? null
          : (expectedDeliveryDate ?? this.expectedDeliveryDate),
      status: status ?? this.status,
      priority: priority ?? this.priority,
      source: source ?? this.source,
      headerDiscountType: headerDiscountType ?? this.headerDiscountType,
      headerDiscountValue: headerDiscountValue ?? this.headerDiscountValue,
      headerDiscountPercent:
          headerDiscountPercent ?? this.headerDiscountPercent,
      headerDiscountFixed: headerDiscountFixed ?? this.headerDiscountFixed,
      notes: notes ?? this.notes,
      paymentTermsLabel: paymentTermsLabel ?? this.paymentTermsLabel,
      lines: lines ?? this.lines,
      auditLog: auditLog ?? this.auditLog,
      createdBy: createdBy ?? this.createdBy,
      linkedInvoiceCodes: linkedInvoiceCodes ?? this.linkedInvoiceCodes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sequenceNumber': sequenceNumber,
        'supplierId': supplierId,
        'supplierCodeSnapshot': supplierCodeSnapshot,
        'supplierNameSnapshot': supplierNameSnapshot,
        'repNameSnapshot': repNameSnapshot,
        'repPhoneSnapshot': repPhoneSnapshot,
        'warehouseId': warehouseId,
        'warehouseNameSnapshot': warehouseNameSnapshot,
        'orderDate': orderDate.toIso8601String(),
        'expectedDeliveryDate': expectedDeliveryDate?.toIso8601String(),
        'status': status.name,
        'priority': priority.name,
        'source': source.name,
        'headerDiscountType': headerDiscountType.name,
        'headerDiscountValue': headerDiscountValue,
        'headerDiscountPercent': headerDiscountPercent,
        'headerDiscountFixed': headerDiscountFixed,
        'notes': notes,
        'paymentTermsLabel': paymentTermsLabel,
        'lines': lines.map((l) => l.toJson()).toList(),
        'auditLog': auditLog.map((a) => a.toJson()).toList(),
        'createdBy': createdBy,
        'linkedInvoiceCodes': linkedInvoiceCodes,
      };

  factory PurchaseOrder.fromJson(Map<String, dynamic> json) {
    final rawDue = json['expectedDeliveryDate'] as String?;
    final rawDiscType = json['headerDiscountType'] as String?;
    final parsedDiscType = rawDiscType != null
        ? HeaderDiscountType.values.byName(rawDiscType)
        : ((json['headerDiscountFixed'] as num?)?.toDouble() ?? 0) > 0
            ? HeaderDiscountType.fixed
            : HeaderDiscountType.percent;
    final parsedDiscVal = (json['headerDiscountValue'] as num?)?.toDouble() ??
        (parsedDiscType == HeaderDiscountType.fixed
            ? ((json['headerDiscountFixed'] as num?)?.toDouble() ?? 0)
            : ((json['headerDiscountPercent'] as num?)?.toDouble() ?? 0));

    return PurchaseOrder(
      id: json['id'] as String,
      sequenceNumber: json['sequenceNumber'] as int,
      supplierId: json['supplierId'] as String,
      supplierCodeSnapshot: json['supplierCodeSnapshot'] as String,
      supplierNameSnapshot: json['supplierNameSnapshot'] as String,
      repNameSnapshot: json['repNameSnapshot'] as String? ?? '',
      repPhoneSnapshot: json['repPhoneSnapshot'] as String? ?? '',
      warehouseId: json['warehouseId'] as String,
      warehouseNameSnapshot: json['warehouseNameSnapshot'] as String,
      orderDate: DateTime.parse(json['orderDate'] as String),
      expectedDeliveryDate:
          rawDue != null ? DateTime.parse(rawDue) : null,
      status: PurchaseOrderStatus.values.byName(json['status'] as String),
      priority:
          PurchaseOrderPriority.values.byName(json['priority'] as String),
      source: PurchaseOrderSource.values.byName(json['source'] as String),
      headerDiscountType: parsedDiscType,
      headerDiscountValue: parsedDiscVal,
      headerDiscountPercent:
          (json['headerDiscountPercent'] as num?)?.toDouble() ?? 0,
      headerDiscountFixed:
          (json['headerDiscountFixed'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String? ?? '',
      paymentTermsLabel: json['paymentTermsLabel'] as String? ?? 'آجل 15 يوم',
      lines: (json['lines'] as List<dynamic>? ?? const [])
          .map((e) => PurchaseOrderLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      auditLog: (json['auditLog'] as List<dynamic>? ?? const [])
          .map(
            (e) => PurchaseOrderAuditEntry.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      createdBy: json['createdBy'] as String? ?? 'طارق إبراهيم',
      linkedInvoiceCodes:
          (json['linkedInvoiceCodes'] as List<dynamic>? ?? const [])
              .cast<String>(),
    );
  }
}
