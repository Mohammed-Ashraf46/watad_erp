import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'purchase_order_models.dart';

enum PurchaseReturnStatus {
  draft('مسودة', 'Draft'),
  posted('معتمد ومخصوم', 'Posted'),
  cancelled('ملغي', 'Cancelled');

  const PurchaseReturnStatus(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PurchaseReturnReason {
  nearExpiry('قرب انتهاء الصلاحية', 'Near Expiry'),
  expired('منتهي الصلاحية', 'Expired'),
  damaged('تالف / كسر', 'Damaged'),
  slowMoving('راكد / استبدال', 'Slow Moving'),
  wrongItem('صنف خاطئ / مخالف', 'Wrong Item'),
  priceDispute('فرق سعر', 'Price Dispute'),
  other('أخرى', 'Other');

  const PurchaseReturnReason(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PurchaseReturnSettlement {
  deductFromBalance('خصم من حساب المورد الآجل', 'Deduct from Balance'),
  cashRefund('استرداد نقدي للخزينة', 'Cash Refund'),
  bankRefund('استرداد بتحويل بنكي / InstaPay', 'Bank / InstaPay Refund');

  const PurchaseReturnSettlement(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

@immutable
class PurchaseReturnLine {
  const PurchaseReturnLine({
    required this.lineId,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.primaryBarcode,
    required this.unitId,
    required this.unitName,
    required this.conversionFactor,
    required this.returnQty,
    this.returnBonusQty = 0,
    this.maxReturnableQtySnapshot,
    this.maxReturnableBonusSnapshot,
    required this.unitNetCost,
    this.reason = PurchaseReturnReason.nearExpiry,
    this.expiryDate,
    this.lineNote,
    this.sourceInvoiceId,
    this.sourceInvoiceCode,
    this.sourceInvoiceLineId,
  });

  final String lineId;
  final String productId;
  final String productCode;
  final String productName;
  final String? primaryBarcode;
  final String unitId;
  final String unitName;
  final double conversionFactor;
  final double returnQty;
  final double returnBonusQty;
  final double? maxReturnableQtySnapshot;
  final double? maxReturnableBonusSnapshot;
  final double unitNetCost;
  final PurchaseReturnReason reason;
  final DateTime? expiryDate;
  final String? lineNote;
  final String? sourceInvoiceId;
  final String? sourceInvoiceCode;
  final String? sourceInvoiceLineId;

  // Pure accounting & anti-over-return getters
  double get totalReturnedUnits => returnQty + returnBonusQty;
  double get totalBasePieces => totalReturnedUnits * conversionFactor;
  double get lineNetTotal => returnQty * unitNetCost;

  double get effectivePieceCost =>
      totalBasePieces <= 0 ? 0.0 : lineNetTotal / totalBasePieces;

  bool get exceedsInvoiceLimit =>
      maxReturnableQtySnapshot != null &&
      returnQty > maxReturnableQtySnapshot! + 0.001;

  PurchaseReturnLine copyWith({
    String? lineId,
    String? productId,
    String? productCode,
    String? productName,
    String? primaryBarcode,
    String? unitId,
    String? unitName,
    double? conversionFactor,
    double? returnQty,
    double? returnBonusQty,
    double? maxReturnableQtySnapshot,
    double? maxReturnableBonusSnapshot,
    double? unitNetCost,
    PurchaseReturnReason? reason,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    String? lineNote,
    String? sourceInvoiceId,
    String? sourceInvoiceCode,
    String? sourceInvoiceLineId,
  }) {
    return PurchaseReturnLine(
      lineId: lineId ?? this.lineId,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      primaryBarcode: primaryBarcode ?? this.primaryBarcode,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      conversionFactor: conversionFactor ?? this.conversionFactor,
      returnQty: returnQty ?? this.returnQty,
      returnBonusQty: returnBonusQty ?? this.returnBonusQty,
      maxReturnableQtySnapshot:
          maxReturnableQtySnapshot ?? this.maxReturnableQtySnapshot,
      maxReturnableBonusSnapshot:
          maxReturnableBonusSnapshot ?? this.maxReturnableBonusSnapshot,
      unitNetCost: unitNetCost ?? this.unitNetCost,
      reason: reason ?? this.reason,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      lineNote: lineNote ?? this.lineNote,
      sourceInvoiceId: sourceInvoiceId ?? this.sourceInvoiceId,
      sourceInvoiceCode: sourceInvoiceCode ?? this.sourceInvoiceCode,
      sourceInvoiceLineId: sourceInvoiceLineId ?? this.sourceInvoiceLineId,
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
        'returnQty': returnQty,
        'returnBonusQty': returnBonusQty,
        'maxReturnableQtySnapshot': maxReturnableQtySnapshot,
        'maxReturnableBonusSnapshot': maxReturnableBonusSnapshot,
        'unitNetCost': unitNetCost,
        'reason': reason.name,
        'expiryDate': expiryDate?.toIso8601String(),
        'lineNote': lineNote,
        'sourceInvoiceId': sourceInvoiceId,
        'sourceInvoiceCode': sourceInvoiceCode,
        'sourceInvoiceLineId': sourceInvoiceLineId,
      };

  factory PurchaseReturnLine.fromJson(Map<String, dynamic> json) {
    return PurchaseReturnLine(
      lineId: json['lineId'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      primaryBarcode: json['primaryBarcode'] as String?,
      unitId: json['unitId'] as String,
      unitName: json['unitName'] as String,
      conversionFactor: (json['conversionFactor'] as num).toDouble(),
      returnQty: (json['returnQty'] as num).toDouble(),
      returnBonusQty: (json['returnBonusQty'] as num?)?.toDouble() ?? 0,
      maxReturnableQtySnapshot:
          (json['maxReturnableQtySnapshot'] as num?)?.toDouble(),
      maxReturnableBonusSnapshot:
          (json['maxReturnableBonusSnapshot'] as num?)?.toDouble(),
      unitNetCost: (json['unitNetCost'] as num).toDouble(),
      reason: PurchaseReturnReason.values.byName(
        json['reason'] as String? ?? PurchaseReturnReason.nearExpiry.name,
      ),
      expiryDate: json['expiryDate'] != null
          ? DateTime.parse(json['expiryDate'] as String)
          : null,
      lineNote: json['lineNote'] as String?,
      sourceInvoiceId: json['sourceInvoiceId'] as String?,
      sourceInvoiceCode: json['sourceInvoiceCode'] as String?,
      sourceInvoiceLineId: json['sourceInvoiceLineId'] as String?,
    );
  }
}

@immutable
class PurchaseReturn {
  const PurchaseReturn({
    required this.id,
    required this.sequenceNumber,
    required this.supplierId,
    required this.supplierCodeSnapshot,
    required this.supplierNameSnapshot,
    required this.warehouseId,
    required this.warehouseNameSnapshot,
    required this.returnDate,
    this.status = PurchaseReturnStatus.draft,
    this.settlementMethod = PurchaseReturnSettlement.deductFromBalance,
    this.defaultReason = PurchaseReturnReason.nearExpiry,
    this.supplierCreditNoteNumber,
    this.linkedInvoiceId,
    this.linkedInvoiceCode,
    this.headerDeductionType = HeaderDiscountType.percent,
    this.headerDeductionValue = 0,
    this.notes = '',
    this.lines = const [],
    this.createdBy = 'طارق إبراهيم',
    this.postedBy,
    this.postedAt,
    this.cancellationReason,
  });

  final String id;
  final int sequenceNumber;
  final String supplierId;
  final String supplierCodeSnapshot;
  final String supplierNameSnapshot;
  final String warehouseId;
  final String warehouseNameSnapshot;
  final DateTime returnDate;
  final PurchaseReturnStatus status;
  final PurchaseReturnSettlement settlementMethod;
  final PurchaseReturnReason defaultReason;
  final String? supplierCreditNoteNumber;
  final String? linkedInvoiceId;
  final String? linkedInvoiceCode;
  final HeaderDiscountType headerDeductionType;
  final double headerDeductionValue;
  final String notes;
  final List<PurchaseReturnLine> lines;
  final String createdBy;
  final String? postedBy;
  final DateTime? postedAt;
  final String? cancellationReason;

  static String formatCode(int sequenceNumber) =>
      'PR${sequenceNumber.toString().padLeft(9, '0')}';

  String get code => formatCode(sequenceNumber);

  int get linesCount => lines.length;

  double get totalReturnedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.returnQty);

  double get totalBonusReturnedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.returnBonusQty);

  double get linesSubtotal =>
      lines.fold(0.0, (sum, l) => sum + l.lineNetTotal);

  double get headerDeductionAmount {
    if (headerDeductionValue <= 0 || linesSubtotal <= 0) return 0.0;
    if (headerDeductionType == HeaderDiscountType.percent) {
      final pct = headerDeductionValue.clamp(0.0, 100.0);
      return (linesSubtotal * (pct / 100)).clamp(0.0, linesSubtotal);
    }
    return headerDeductionValue.clamp(0.0, linesSubtotal);
  }

  double get netTotal => math.max(0.0, linesSubtotal - headerDeductionAmount);

  bool get isLinkedToInvoice =>
      linkedInvoiceId != null && linkedInvoiceId!.isNotEmpty;

  PurchaseReturn copyWith({
    String? id,
    int? sequenceNumber,
    String? supplierId,
    String? supplierCodeSnapshot,
    String? supplierNameSnapshot,
    String? warehouseId,
    String? warehouseNameSnapshot,
    DateTime? returnDate,
    PurchaseReturnStatus? status,
    PurchaseReturnSettlement? settlementMethod,
    PurchaseReturnReason? defaultReason,
    String? supplierCreditNoteNumber,
    String? linkedInvoiceId,
    String? linkedInvoiceCode,
    HeaderDiscountType? headerDeductionType,
    double? headerDeductionValue,
    String? notes,
    List<PurchaseReturnLine>? lines,
    String? createdBy,
    String? postedBy,
    DateTime? postedAt,
    String? cancellationReason,
  }) {
    return PurchaseReturn(
      id: id ?? this.id,
      sequenceNumber: sequenceNumber ?? this.sequenceNumber,
      supplierId: supplierId ?? this.supplierId,
      supplierCodeSnapshot: supplierCodeSnapshot ?? this.supplierCodeSnapshot,
      supplierNameSnapshot: supplierNameSnapshot ?? this.supplierNameSnapshot,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseNameSnapshot:
          warehouseNameSnapshot ?? this.warehouseNameSnapshot,
      returnDate: returnDate ?? this.returnDate,
      status: status ?? this.status,
      settlementMethod: settlementMethod ?? this.settlementMethod,
      defaultReason: defaultReason ?? this.defaultReason,
      supplierCreditNoteNumber:
          supplierCreditNoteNumber ?? this.supplierCreditNoteNumber,
      linkedInvoiceId: linkedInvoiceId ?? this.linkedInvoiceId,
      linkedInvoiceCode: linkedInvoiceCode ?? this.linkedInvoiceCode,
      headerDeductionType: headerDeductionType ?? this.headerDeductionType,
      headerDeductionValue: headerDeductionValue ?? this.headerDeductionValue,
      notes: notes ?? this.notes,
      lines: lines ?? this.lines,
      createdBy: createdBy ?? this.createdBy,
      postedBy: postedBy ?? this.postedBy,
      postedAt: postedAt ?? this.postedAt,
      cancellationReason: cancellationReason ?? this.cancellationReason,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sequenceNumber': sequenceNumber,
        'supplierId': supplierId,
        'supplierCodeSnapshot': supplierCodeSnapshot,
        'supplierNameSnapshot': supplierNameSnapshot,
        'warehouseId': warehouseId,
        'warehouseNameSnapshot': warehouseNameSnapshot,
        'returnDate': returnDate.toIso8601String(),
        'status': status.name,
        'settlementMethod': settlementMethod.name,
        'defaultReason': defaultReason.name,
        'supplierCreditNoteNumber': supplierCreditNoteNumber,
        'linkedInvoiceId': linkedInvoiceId,
        'linkedInvoiceCode': linkedInvoiceCode,
        'headerDeductionType': headerDeductionType.name,
        'headerDeductionValue': headerDeductionValue,
        'notes': notes,
        'lines': lines.map((l) => l.toJson()).toList(),
        'createdBy': createdBy,
        'postedBy': postedBy,
        'postedAt': postedAt?.toIso8601String(),
        'cancellationReason': cancellationReason,
      };

  factory PurchaseReturn.fromJson(Map<String, dynamic> json) {
    return PurchaseReturn(
      id: json['id'] as String,
      sequenceNumber: json['sequenceNumber'] as int,
      supplierId: json['supplierId'] as String,
      supplierCodeSnapshot: json['supplierCodeSnapshot'] as String,
      supplierNameSnapshot: json['supplierNameSnapshot'] as String,
      warehouseId: json['warehouseId'] as String,
      warehouseNameSnapshot: json['warehouseNameSnapshot'] as String,
      returnDate: DateTime.parse(json['returnDate'] as String),
      status: PurchaseReturnStatus.values.byName(json['status'] as String),
      settlementMethod: PurchaseReturnSettlement.values.byName(
        json['settlementMethod'] as String? ??
            PurchaseReturnSettlement.deductFromBalance.name,
      ),
      defaultReason: PurchaseReturnReason.values.byName(
        json['defaultReason'] as String? ??
            PurchaseReturnReason.nearExpiry.name,
      ),
      supplierCreditNoteNumber: json['supplierCreditNoteNumber'] as String?,
      linkedInvoiceId: json['linkedInvoiceId'] as String?,
      linkedInvoiceCode: json['linkedInvoiceCode'] as String?,
      headerDeductionType: HeaderDiscountType.values.byName(
        json['headerDeductionType'] as String? ??
            HeaderDiscountType.percent.name,
      ),
      headerDeductionValue:
          (json['headerDeductionValue'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String? ?? '',
      lines: (json['lines'] as List<dynamic>? ?? const [])
          .map((e) => PurchaseReturnLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdBy: json['createdBy'] as String? ?? 'طارق إبراهيم',
      postedBy: json['postedBy'] as String?,
      postedAt: json['postedAt'] != null
          ? DateTime.parse(json['postedAt'] as String)
          : null,
      cancellationReason: json['cancellationReason'] as String?,
    );
  }
}
