import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum GoodsReceiptStatus {
  draft('مسودة', 'Draft'),
  posted('مستلم — بانتظار الفاتورة', 'Posted / Awaiting Invoice'),
  partiallyInvoiced('مفوتر جزئياً', 'Partially Invoiced'),
  invoiced('مفوتر بالكامل', 'Fully Invoiced'),
  cancelled('ملغي', 'Cancelled');

  const GoodsReceiptStatus(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum GoodsReceiptOrigin {
  manualGrn('سند توريد مخزني', 'Manual GRN'),
  autoFromInvoice('توريد تلقائي من فاتورة', 'Auto from Invoice');

  const GoodsReceiptOrigin(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum ReceivingPolicy {
  directInvoiceAllowed(
    'مرن / سريع — الفاتورة تستلم المخزن تلقائياً',
    'Direct Invoice Allowed',
  ),
  requireGrnBeforeInvoice(
    'رقابي — إلزام سند توريد مخزني قبل الفاتورة',
    'Require GRN Before Invoice',
  );

  const ReceivingPolicy(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

@immutable
class PurchasingControlSettings {
  const PurchasingControlSettings({
    this.receivingPolicy = ReceivingPolicy.directInvoiceAllowed,
    this.blindReceivingMode = false,
    this.priceVarianceTolerancePercent = 3.0,
    this.blockOverInvoicingBeyondGrn = true,
  });

  final ReceivingPolicy receivingPolicy;
  final bool blindReceivingMode;
  final double priceVarianceTolerancePercent;
  final bool blockOverInvoicingBeyondGrn;

  PurchasingControlSettings copyWith({
    ReceivingPolicy? receivingPolicy,
    bool? blindReceivingMode,
    double? priceVarianceTolerancePercent,
    bool? blockOverInvoicingBeyondGrn,
  }) {
    return PurchasingControlSettings(
      receivingPolicy: receivingPolicy ?? this.receivingPolicy,
      blindReceivingMode: blindReceivingMode ?? this.blindReceivingMode,
      priceVarianceTolerancePercent:
          priceVarianceTolerancePercent ?? this.priceVarianceTolerancePercent,
      blockOverInvoicingBeyondGrn:
          blockOverInvoicingBeyondGrn ?? this.blockOverInvoicingBeyondGrn,
    );
  }
}

@immutable
class GoodsReceiptLine {
  const GoodsReceiptLine({
    required this.lineId,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.primaryBarcode,
    required this.unitId,
    required this.unitName,
    required this.conversionFactor,
    this.orderedQtySnapshot,
    required this.receivedQty,
    this.bonusQty = 0,
    this.rejectedQty = 0,
    this.rejectionReason,
    this.invoicedQty = 0,
    this.invoicedBonusQty = 0,
    required this.provisionalUnitCost,
    this.expiryDate,
    this.batchNumber,
    this.lineNote,
    this.sourcePurchaseOrderId,
    this.sourcePurchaseOrderCode,
    this.sourcePurchaseOrderLineId,
  });

  final String lineId;
  final String productId;
  final String productCode;
  final String productName;
  final String? primaryBarcode;
  final String unitId;
  final String unitName;
  final double conversionFactor;
  final double? orderedQtySnapshot;
  final double receivedQty;
  final double bonusQty;
  final double rejectedQty;
  final String? rejectionReason;
  final double invoicedQty;
  final double invoicedBonusQty;
  final double provisionalUnitCost;
  final DateTime? expiryDate;
  final String? batchNumber;
  final String? lineNote;
  final String? sourcePurchaseOrderId;
  final String? sourcePurchaseOrderCode;
  final String? sourcePurchaseOrderLineId;

  // Pure door inspection & billing progress getters
  double get totalAcceptedUnits => receivedQty + bonusQty;
  double get totalAcceptedBasePieces => totalAcceptedUnits * conversionFactor;
  double get remainingToInvoiceQty => math.max(0.0, receivedQty - invoicedQty);
  double get remainingToInvoiceBonus =>
      math.max(0.0, bonusQty - invoicedBonusQty);

  bool get isFullyInvoiced =>
      remainingToInvoiceQty <= 0.001 && remainingToInvoiceBonus <= 0.001;

  double get invoicingProgress => totalAcceptedUnits <= 0
      ? 1.0
      : ((invoicedQty + invoicedBonusQty) / totalAcceptedUnits).clamp(0.0, 1.0);

  double get provisionalLineTotal => receivedQty * provisionalUnitCost;

  double get shortageAgainstOrder => orderedQtySnapshot == null
      ? 0.0
      : math.max(0.0, orderedQtySnapshot! - receivedQty);

  GoodsReceiptLine copyWith({
    String? lineId,
    String? productId,
    String? productCode,
    String? productName,
    String? primaryBarcode,
    String? unitId,
    String? unitName,
    double? conversionFactor,
    double? orderedQtySnapshot,
    double? receivedQty,
    double? bonusQty,
    double? rejectedQty,
    String? rejectionReason,
    double? invoicedQty,
    double? invoicedBonusQty,
    double? provisionalUnitCost,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    String? batchNumber,
    String? lineNote,
    String? sourcePurchaseOrderId,
    String? sourcePurchaseOrderCode,
    String? sourcePurchaseOrderLineId,
  }) {
    return GoodsReceiptLine(
      lineId: lineId ?? this.lineId,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      primaryBarcode: primaryBarcode ?? this.primaryBarcode,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      conversionFactor: conversionFactor ?? this.conversionFactor,
      orderedQtySnapshot: orderedQtySnapshot ?? this.orderedQtySnapshot,
      receivedQty: receivedQty ?? this.receivedQty,
      bonusQty: bonusQty ?? this.bonusQty,
      rejectedQty: rejectedQty ?? this.rejectedQty,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      invoicedQty: invoicedQty ?? this.invoicedQty,
      invoicedBonusQty: invoicedBonusQty ?? this.invoicedBonusQty,
      provisionalUnitCost: provisionalUnitCost ?? this.provisionalUnitCost,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      batchNumber: batchNumber ?? this.batchNumber,
      lineNote: lineNote ?? this.lineNote,
      sourcePurchaseOrderId:
          sourcePurchaseOrderId ?? this.sourcePurchaseOrderId,
      sourcePurchaseOrderCode:
          sourcePurchaseOrderCode ?? this.sourcePurchaseOrderCode,
      sourcePurchaseOrderLineId:
          sourcePurchaseOrderLineId ?? this.sourcePurchaseOrderLineId,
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
        'orderedQtySnapshot': orderedQtySnapshot,
        'receivedQty': receivedQty,
        'bonusQty': bonusQty,
        'rejectedQty': rejectedQty,
        'rejectionReason': rejectionReason,
        'invoicedQty': invoicedQty,
        'invoicedBonusQty': invoicedBonusQty,
        'provisionalUnitCost': provisionalUnitCost,
        'expiryDate': expiryDate?.toIso8601String(),
        'batchNumber': batchNumber,
        'lineNote': lineNote,
        'sourcePurchaseOrderId': sourcePurchaseOrderId,
        'sourcePurchaseOrderCode': sourcePurchaseOrderCode,
        'sourcePurchaseOrderLineId': sourcePurchaseOrderLineId,
      };

  factory GoodsReceiptLine.fromJson(Map<String, dynamic> json) {
    return GoodsReceiptLine(
      lineId: json['lineId'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      primaryBarcode: json['primaryBarcode'] as String?,
      unitId: json['unitId'] as String,
      unitName: json['unitName'] as String,
      conversionFactor: (json['conversionFactor'] as num).toDouble(),
      orderedQtySnapshot: (json['orderedQtySnapshot'] as num?)?.toDouble(),
      receivedQty: (json['receivedQty'] as num).toDouble(),
      bonusQty: (json['bonusQty'] as num?)?.toDouble() ?? 0,
      rejectedQty: (json['rejectedQty'] as num?)?.toDouble() ?? 0,
      rejectionReason: json['rejectionReason'] as String?,
      invoicedQty: (json['invoicedQty'] as num?)?.toDouble() ?? 0,
      invoicedBonusQty: (json['invoicedBonusQty'] as num?)?.toDouble() ?? 0,
      provisionalUnitCost: (json['provisionalUnitCost'] as num).toDouble(),
      expiryDate: json['expiryDate'] != null
          ? DateTime.parse(json['expiryDate'] as String)
          : null,
      batchNumber: json['batchNumber'] as String?,
      lineNote: json['lineNote'] as String?,
      sourcePurchaseOrderId: json['sourcePurchaseOrderId'] as String?,
      sourcePurchaseOrderCode: json['sourcePurchaseOrderCode'] as String?,
      sourcePurchaseOrderLineId: json['sourcePurchaseOrderLineId'] as String?,
    );
  }
}

@immutable
class GoodsReceiptNote {
  const GoodsReceiptNote({
    required this.id,
    required this.sequenceNumber,
    this.origin = GoodsReceiptOrigin.manualGrn,
    this.status = GoodsReceiptStatus.draft,
    required this.supplierId,
    required this.supplierCodeSnapshot,
    required this.supplierNameSnapshot,
    required this.warehouseId,
    required this.warehouseNameSnapshot,
    required this.receiptDate,
    this.deliveryNoteNumber,
    this.driverOrVehicleNote,
    this.linkedPurchaseOrderIds = const [],
    this.linkedPurchaseOrderCodes = const [],
    this.linkedInvoiceIds = const [],
    this.linkedInvoiceCodes = const [],
    this.notes = '',
    this.lines = const [],
    this.createdBy = 'طارق إبراهيم',
    this.postedBy,
    this.postedAt,
    this.cancellationReason,
  });

  final String id;
  final int sequenceNumber;
  final GoodsReceiptOrigin origin;
  final GoodsReceiptStatus status;
  final String supplierId;
  final String supplierCodeSnapshot;
  final String supplierNameSnapshot;
  final String warehouseId;
  final String warehouseNameSnapshot;
  final DateTime receiptDate;
  final String? deliveryNoteNumber;
  final String? driverOrVehicleNote;
  final List<String> linkedPurchaseOrderIds;
  final List<String> linkedPurchaseOrderCodes;
  final List<String> linkedInvoiceIds;
  final List<String> linkedInvoiceCodes;
  final String notes;
  final List<GoodsReceiptLine> lines;
  final String createdBy;
  final String? postedBy;
  final DateTime? postedAt;
  final String? cancellationReason;

  static String formatCode(int sequenceNumber) =>
      'GRN${sequenceNumber.toString().padLeft(9, '0')}';

  String get code => formatCode(sequenceNumber);

  int get linesCount => lines.length;

  double get totalReceivedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.receivedQty);

  double get totalBonusUnits => lines.fold(0.0, (sum, l) => sum + l.bonusQty);

  double get totalAcceptedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.totalAcceptedUnits);

  double get totalRejectedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.rejectedQty);

  double get provisionalNetTotal =>
      lines.fold(0.0, (sum, l) => sum + l.provisionalLineTotal);

  double get invoicingProgress {
    final accepted = totalAcceptedUnits;
    if (accepted <= 0) return 1.0;
    final invoiced = lines.fold(
      0.0,
      (sum, l) => sum + l.invoicedQty + l.invoicedBonusQty,
    );
    return (invoiced / accepted).clamp(0.0, 1.0);
  }

  bool get hasPendingInvoiceQty =>
      (status == GoodsReceiptStatus.posted ||
          status == GoodsReceiptStatus.partiallyInvoiced) &&
      lines.any(
        (l) =>
            l.remainingToInvoiceQty > 0.001 ||
            l.remainingToInvoiceBonus > 0.001,
      );

  bool get hasRejectedItems => totalRejectedUnits > 0;

  bool get hasExpiryDates => lines.any((l) => l.expiryDate != null);

  GoodsReceiptNote copyWith({
    String? id,
    int? sequenceNumber,
    GoodsReceiptOrigin? origin,
    GoodsReceiptStatus? status,
    String? supplierId,
    String? supplierCodeSnapshot,
    String? supplierNameSnapshot,
    String? warehouseId,
    String? warehouseNameSnapshot,
    DateTime? receiptDate,
    String? deliveryNoteNumber,
    String? driverOrVehicleNote,
    List<String>? linkedPurchaseOrderIds,
    List<String>? linkedPurchaseOrderCodes,
    List<String>? linkedInvoiceIds,
    List<String>? linkedInvoiceCodes,
    String? notes,
    List<GoodsReceiptLine>? lines,
    String? createdBy,
    String? postedBy,
    DateTime? postedAt,
    String? cancellationReason,
  }) {
    return GoodsReceiptNote(
      id: id ?? this.id,
      sequenceNumber: sequenceNumber ?? this.sequenceNumber,
      origin: origin ?? this.origin,
      status: status ?? this.status,
      supplierId: supplierId ?? this.supplierId,
      supplierCodeSnapshot: supplierCodeSnapshot ?? this.supplierCodeSnapshot,
      supplierNameSnapshot: supplierNameSnapshot ?? this.supplierNameSnapshot,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseNameSnapshot:
          warehouseNameSnapshot ?? this.warehouseNameSnapshot,
      receiptDate: receiptDate ?? this.receiptDate,
      deliveryNoteNumber: deliveryNoteNumber ?? this.deliveryNoteNumber,
      driverOrVehicleNote: driverOrVehicleNote ?? this.driverOrVehicleNote,
      linkedPurchaseOrderIds:
          linkedPurchaseOrderIds ?? this.linkedPurchaseOrderIds,
      linkedPurchaseOrderCodes:
          linkedPurchaseOrderCodes ?? this.linkedPurchaseOrderCodes,
      linkedInvoiceIds: linkedInvoiceIds ?? this.linkedInvoiceIds,
      linkedInvoiceCodes: linkedInvoiceCodes ?? this.linkedInvoiceCodes,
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
        'origin': origin.name,
        'status': status.name,
        'supplierId': supplierId,
        'supplierCodeSnapshot': supplierCodeSnapshot,
        'supplierNameSnapshot': supplierNameSnapshot,
        'warehouseId': warehouseId,
        'warehouseNameSnapshot': warehouseNameSnapshot,
        'receiptDate': receiptDate.toIso8601String(),
        'deliveryNoteNumber': deliveryNoteNumber,
        'driverOrVehicleNote': driverOrVehicleNote,
        'linkedPurchaseOrderIds': linkedPurchaseOrderIds,
        'linkedPurchaseOrderCodes': linkedPurchaseOrderCodes,
        'linkedInvoiceIds': linkedInvoiceIds,
        'linkedInvoiceCodes': linkedInvoiceCodes,
        'notes': notes,
        'lines': lines.map((l) => l.toJson()).toList(),
        'createdBy': createdBy,
        'postedBy': postedBy,
        'postedAt': postedAt?.toIso8601String(),
        'cancellationReason': cancellationReason,
      };

  factory GoodsReceiptNote.fromJson(Map<String, dynamic> json) {
    return GoodsReceiptNote(
      id: json['id'] as String,
      sequenceNumber: json['sequenceNumber'] as int,
      origin: GoodsReceiptOrigin.values.byName(
        json['origin'] as String? ?? GoodsReceiptOrigin.manualGrn.name,
      ),
      status: GoodsReceiptStatus.values.byName(json['status'] as String),
      supplierId: json['supplierId'] as String,
      supplierCodeSnapshot: json['supplierCodeSnapshot'] as String,
      supplierNameSnapshot: json['supplierNameSnapshot'] as String,
      warehouseId: json['warehouseId'] as String,
      warehouseNameSnapshot: json['warehouseNameSnapshot'] as String,
      receiptDate: DateTime.parse(json['receiptDate'] as String),
      deliveryNoteNumber: json['deliveryNoteNumber'] as String?,
      driverOrVehicleNote: json['driverOrVehicleNote'] as String?,
      linkedPurchaseOrderIds:
          (json['linkedPurchaseOrderIds'] as List<dynamic>? ?? const [])
              .cast<String>(),
      linkedPurchaseOrderCodes:
          (json['linkedPurchaseOrderCodes'] as List<dynamic>? ?? const [])
              .cast<String>(),
      linkedInvoiceIds:
          (json['linkedInvoiceIds'] as List<dynamic>? ?? const [])
              .cast<String>(),
      linkedInvoiceCodes:
          (json['linkedInvoiceCodes'] as List<dynamic>? ?? const [])
              .cast<String>(),
      notes: json['notes'] as String? ?? '',
      lines: (json['lines'] as List<dynamic>? ?? const [])
          .map((e) => GoodsReceiptLine.fromJson(e as Map<String, dynamic>))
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
