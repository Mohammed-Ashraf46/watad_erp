import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'purchase_order_models.dart';

enum PurchaseInvoiceStatus {
  draft('مسودة', 'Draft'),
  posted('معتمدة', 'Posted'),
  cancelled('ملغاة', 'Cancelled');

  const PurchaseInvoiceStatus(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PurchasePaymentMethod {
  credit('آجل', 'Credit'),
  cash('نقدي من الخزينة', 'Cash'),
  bankTransfer('تحويل بنكي / InstaPay', 'Bank / InstaPay'),
  partialCash('دفعة مقدمة + آجل', 'Partial + Credit');

  const PurchasePaymentMethod(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PurchasePaymentStatus {
  unpaid('آجل / غير مسدد', 'Unpaid'),
  partiallyPaid('سداد جزئي', 'Partially Paid'),
  paid('مسدد بالكامل', 'Paid');

  const PurchasePaymentStatus(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

/// Optional breakdown snapshot when net unit cost is computed from a supplier's
/// paper invoice (gross price -> cascading discounts -> fixed discount -> tax).
@immutable
class PaperInvoiceCostBreakdown {
  const PaperInvoiceCostBreakdown({
    required this.paperGrossUnitPrice,
    this.discount1Percent = 0,
    this.discount2Percent = 0,
    this.fixedDiscountPerUnit = 0,
    this.taxPercent = 0,
  });

  final double paperGrossUnitPrice;
  final double discount1Percent;
  final double discount2Percent;
  final double fixedDiscountPerUnit;
  final double taxPercent;

  double get computedNetUnitCost {
    final afterD1 =
        paperGrossUnitPrice * (1 - (discount1Percent.clamp(0.0, 100.0) / 100));
    final afterD2 =
        afterD1 * (1 - (discount2Percent.clamp(0.0, 100.0) / 100));
    final afterFixed = math.max(0.0, afterD2 - fixedDiscountPerUnit);
    final withTax = afterFixed * (1 + (taxPercent.clamp(0.0, 100.0) / 100));
    return math.max(0.0, withTax);
  }

  PaperInvoiceCostBreakdown copyWith({
    double? paperGrossUnitPrice,
    double? discount1Percent,
    double? discount2Percent,
    double? fixedDiscountPerUnit,
    double? taxPercent,
  }) {
    return PaperInvoiceCostBreakdown(
      paperGrossUnitPrice: paperGrossUnitPrice ?? this.paperGrossUnitPrice,
      discount1Percent: discount1Percent ?? this.discount1Percent,
      discount2Percent: discount2Percent ?? this.discount2Percent,
      fixedDiscountPerUnit: fixedDiscountPerUnit ?? this.fixedDiscountPerUnit,
      taxPercent: taxPercent ?? this.taxPercent,
    );
  }

  Map<String, dynamic> toJson() => {
        'paperGrossUnitPrice': paperGrossUnitPrice,
        'discount1Percent': discount1Percent,
        'discount2Percent': discount2Percent,
        'fixedDiscountPerUnit': fixedDiscountPerUnit,
        'taxPercent': taxPercent,
      };

  factory PaperInvoiceCostBreakdown.fromJson(Map<String, dynamic> json) {
    return PaperInvoiceCostBreakdown(
      paperGrossUnitPrice: (json['paperGrossUnitPrice'] as num).toDouble(),
      discount1Percent: (json['discount1Percent'] as num?)?.toDouble() ?? 0,
      discount2Percent: (json['discount2Percent'] as num?)?.toDouble() ?? 0,
      fixedDiscountPerUnit:
          (json['fixedDiscountPerUnit'] as num?)?.toDouble() ?? 0,
      taxPercent: (json['taxPercent'] as num?)?.toDouble() ?? 0,
    );
  }
}

@immutable
class PurchaseInvoiceLine {
  const PurchaseInvoiceLine({
    required this.lineId,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.primaryBarcode,
    required this.unitId,
    required this.unitName,
    required this.conversionFactor,
    required this.receivedQty,
    this.bonusQty = 0,
    this.returnedQty = 0,
    this.returnedBonusQty = 0,
    required this.unitNetCost,
    this.paperBreakdown,
    this.lastNetCostSnapshot = 0,
    this.sellingPrice = 0,
    this.catalogSellingPriceSnapshot = 0,
    this.expiryDate,
    this.batchNumber,
    this.lineNote,
    this.sourcePurchaseOrderId,
    this.sourcePurchaseOrderCode,
    this.sourcePurchaseOrderLineId,
    this.sourceGrnId,
    this.sourceGrnCode,
    this.sourceGrnLineId,
    this.provisionalUnitCostSnapshot,
  });

  final String lineId;
  final String productId;
  final String productCode;
  final String productName;
  final String? primaryBarcode;
  final String unitId;
  final String unitName;
  final double conversionFactor;
  final double receivedQty;
  final double bonusQty;
  final double returnedQty;
  final double returnedBonusQty;
  final double unitNetCost;
  final PaperInvoiceCostBreakdown? paperBreakdown;
  final double lastNetCostSnapshot;
  final double sellingPrice;
  final double catalogSellingPriceSnapshot;
  final DateTime? expiryDate;
  final String? batchNumber;
  final String? lineNote;
  final String? sourcePurchaseOrderId;
  final String? sourcePurchaseOrderCode;
  final String? sourcePurchaseOrderLineId;
  final String? sourceGrnId;
  final String? sourceGrnCode;
  final String? sourceGrnLineId;
  final double? provisionalUnitCostSnapshot;

  bool get isBackedByGrn => sourceGrnId != null && sourceGrnId!.isNotEmpty;

  // Pure accounting math getters (Net-First Pricing)
  double get totalReceivedUnits => receivedQty + bonusQty;
  double get remainingReturnableQty => math.max(0.0, receivedQty - returnedQty);
  double get remainingReturnableBonus =>
      math.max(0.0, bonusQty - returnedBonusQty);
  double get totalBasePieces => totalReceivedUnits * conversionFactor;
  double get lineNetTotal => receivedQty * unitNetCost;

  double get effectiveUnitCost =>
      totalReceivedUnits <= 0 ? 0.0 : lineNetTotal / totalReceivedUnits;

  double get effectivePieceNetCost =>
      totalBasePieces <= 0 ? 0.0 : lineNetTotal / totalBasePieces;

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

  PurchaseInvoiceLine copyWith({
    String? lineId,
    String? productId,
    String? productCode,
    String? productName,
    String? primaryBarcode,
    String? unitId,
    String? unitName,
    double? conversionFactor,
    double? receivedQty,
    double? bonusQty,
    double? returnedQty,
    double? returnedBonusQty,
    double? unitNetCost,
    PaperInvoiceCostBreakdown? paperBreakdown,
    bool clearPaperBreakdown = false,
    double? lastNetCostSnapshot,
    double? sellingPrice,
    double? catalogSellingPriceSnapshot,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    String? batchNumber,
    String? lineNote,
    String? sourcePurchaseOrderId,
    String? sourcePurchaseOrderCode,
    String? sourcePurchaseOrderLineId,
    String? sourceGrnId,
    String? sourceGrnCode,
    String? sourceGrnLineId,
    double? provisionalUnitCostSnapshot,
  }) {
    return PurchaseInvoiceLine(
      lineId: lineId ?? this.lineId,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      primaryBarcode: primaryBarcode ?? this.primaryBarcode,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      conversionFactor: conversionFactor ?? this.conversionFactor,
      receivedQty: receivedQty ?? this.receivedQty,
      bonusQty: bonusQty ?? this.bonusQty,
      returnedQty: returnedQty ?? this.returnedQty,
      returnedBonusQty: returnedBonusQty ?? this.returnedBonusQty,
      unitNetCost: unitNetCost ?? this.unitNetCost,
      paperBreakdown: clearPaperBreakdown
          ? null
          : (paperBreakdown ?? this.paperBreakdown),
      lastNetCostSnapshot: lastNetCostSnapshot ?? this.lastNetCostSnapshot,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      catalogSellingPriceSnapshot:
          catalogSellingPriceSnapshot ?? this.catalogSellingPriceSnapshot,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      batchNumber: batchNumber ?? this.batchNumber,
      lineNote: lineNote ?? this.lineNote,
      sourcePurchaseOrderId:
          sourcePurchaseOrderId ?? this.sourcePurchaseOrderId,
      sourcePurchaseOrderCode:
          sourcePurchaseOrderCode ?? this.sourcePurchaseOrderCode,
      sourcePurchaseOrderLineId:
          sourcePurchaseOrderLineId ?? this.sourcePurchaseOrderLineId,
      sourceGrnId: sourceGrnId ?? this.sourceGrnId,
      sourceGrnCode: sourceGrnCode ?? this.sourceGrnCode,
      sourceGrnLineId: sourceGrnLineId ?? this.sourceGrnLineId,
      provisionalUnitCostSnapshot:
          provisionalUnitCostSnapshot ?? this.provisionalUnitCostSnapshot,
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
        'receivedQty': receivedQty,
        'bonusQty': bonusQty,
        'returnedQty': returnedQty,
        'returnedBonusQty': returnedBonusQty,
        'unitNetCost': unitNetCost,
        'paperBreakdown': paperBreakdown?.toJson(),
        'lastNetCostSnapshot': lastNetCostSnapshot,
        'sellingPrice': sellingPrice,
        'catalogSellingPriceSnapshot': catalogSellingPriceSnapshot,
        'expiryDate': expiryDate?.toIso8601String(),
        'batchNumber': batchNumber,
        'lineNote': lineNote,
        'sourcePurchaseOrderId': sourcePurchaseOrderId,
        'sourcePurchaseOrderCode': sourcePurchaseOrderCode,
        'sourcePurchaseOrderLineId': sourcePurchaseOrderLineId,
        'sourceGrnId': sourceGrnId,
        'sourceGrnCode': sourceGrnCode,
        'sourceGrnLineId': sourceGrnLineId,
        'provisionalUnitCostSnapshot': provisionalUnitCostSnapshot,
      };

  factory PurchaseInvoiceLine.fromJson(Map<String, dynamic> json) {
    return PurchaseInvoiceLine(
      lineId: json['lineId'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      primaryBarcode: json['primaryBarcode'] as String?,
      unitId: json['unitId'] as String,
      unitName: json['unitName'] as String,
      conversionFactor: (json['conversionFactor'] as num).toDouble(),
      receivedQty: (json['receivedQty'] as num).toDouble(),
      bonusQty: (json['bonusQty'] as num?)?.toDouble() ?? 0,
      returnedQty: (json['returnedQty'] as num?)?.toDouble() ?? 0,
      returnedBonusQty: (json['returnedBonusQty'] as num?)?.toDouble() ?? 0,
      unitNetCost: (json['unitNetCost'] as num).toDouble(),
      paperBreakdown: json['paperBreakdown'] != null
          ? PaperInvoiceCostBreakdown.fromJson(
              json['paperBreakdown'] as Map<String, dynamic>,
            )
          : null,
      lastNetCostSnapshot:
          (json['lastNetCostSnapshot'] as num?)?.toDouble() ?? 0,
      sellingPrice: (json['sellingPrice'] as num?)?.toDouble() ?? 0,
      catalogSellingPriceSnapshot:
          (json['catalogSellingPriceSnapshot'] as num?)?.toDouble() ?? 0,
      expiryDate: json['expiryDate'] != null
          ? DateTime.parse(json['expiryDate'] as String)
          : null,
      batchNumber: json['batchNumber'] as String?,
      lineNote: json['lineNote'] as String?,
      sourcePurchaseOrderId: json['sourcePurchaseOrderId'] as String?,
      sourcePurchaseOrderCode: json['sourcePurchaseOrderCode'] as String?,
      sourcePurchaseOrderLineId: json['sourcePurchaseOrderLineId'] as String?,
      sourceGrnId: json['sourceGrnId'] as String?,
      sourceGrnCode: json['sourceGrnCode'] as String?,
      sourceGrnLineId: json['sourceGrnLineId'] as String?,
      provisionalUnitCostSnapshot:
          (json['provisionalUnitCostSnapshot'] as num?)?.toDouble(),
    );
  }
}

@immutable
class PurchaseInvoice {
  const PurchaseInvoice({
    required this.id,
    required this.sequenceNumber,
    this.supplierInvoiceNumber,
    this.paperInvoiceTotal,
    required this.supplierId,
    required this.supplierCodeSnapshot,
    required this.supplierNameSnapshot,
    required this.warehouseId,
    required this.warehouseNameSnapshot,
    required this.invoiceDate,
    this.dueDate,
    this.status = PurchaseInvoiceStatus.draft,
    this.headerDiscountType = HeaderDiscountType.percent,
    this.headerDiscountValue = 0,
    this.paymentMethod = PurchasePaymentMethod.credit,
    this.paidAmount = 0,
    this.linkedPurchaseOrderIds = const [],
    this.linkedPurchaseOrderCodes = const [],
    this.linkedGrnIds = const [],
    this.linkedGrnCodes = const [],
    this.linkedReturnIds = const [],
    this.linkedReturnCodes = const [],
    this.autoGrnCode,
    this.isStockPosted = false,
    this.notes = '',
    this.lines = const [],
    this.createdBy = 'طارق إبراهيم',
    this.postedAt,
    this.postedBy,
    this.cancellationReason,
  });

  final String id;
  final int sequenceNumber;
  final String? supplierInvoiceNumber;
  final double? paperInvoiceTotal;
  final String supplierId;
  final String supplierCodeSnapshot;
  final String supplierNameSnapshot;
  final String warehouseId;
  final String warehouseNameSnapshot;
  final DateTime invoiceDate;
  final DateTime? dueDate;
  final PurchaseInvoiceStatus status;
  final HeaderDiscountType headerDiscountType;
  final double headerDiscountValue;
  final PurchasePaymentMethod paymentMethod;
  final double paidAmount;
  final List<String> linkedPurchaseOrderIds;
  final List<String> linkedPurchaseOrderCodes;
  final List<String> linkedGrnIds;
  final List<String> linkedGrnCodes;
  final List<String> linkedReturnIds;
  final List<String> linkedReturnCodes;

  bool get hasManualGrnLinks =>
      linkedGrnIds.isNotEmpty || lines.any((l) => l.isBackedByGrn);

  bool get hasReturnableLines =>
      status == PurchaseInvoiceStatus.posted &&
      lines.any(
        (l) =>
            l.remainingReturnableQty > 0.001 ||
            l.remainingReturnableBonus > 0.001,
      );
  final String? autoGrnCode;
  final bool isStockPosted;
  final String notes;
  final List<PurchaseInvoiceLine> lines;
  final String createdBy;
  final DateTime? postedAt;
  final String? postedBy;
  final String? cancellationReason;

  static String formatCode(int sequenceNumber) =>
      'PI${sequenceNumber.toString().padLeft(9, '0')}';

  static String formatAutoGrnCode(int sequenceNumber) =>
      'GRN${sequenceNumber.toString().padLeft(9, '0')}';

  String get code => formatCode(sequenceNumber);

  int get linesCount => lines.length;

  double get totalReceivedUnits =>
      lines.fold(0.0, (sum, l) => sum + l.receivedQty);

  double get totalBonusUnits => lines.fold(0.0, (sum, l) => sum + l.bonusQty);

  double get linesSubtotal =>
      lines.fold(0.0, (sum, l) => sum + l.lineNetTotal);

  double get headerDiscountAmount {
    if (headerDiscountValue <= 0 || linesSubtotal <= 0) return 0.0;
    if (headerDiscountType == HeaderDiscountType.percent) {
      final pct = headerDiscountValue.clamp(0.0, 100.0);
      return (linesSubtotal * (pct / 100)).clamp(0.0, linesSubtotal);
    }
    return headerDiscountValue.clamp(0.0, linesSubtotal);
  }

  double get netTotal => math.max(0.0, linesSubtotal - headerDiscountAmount);

  double get remainingDue => math.max(0.0, netTotal - paidAmount);

  PurchasePaymentStatus get paymentStatus {
    if (netTotal <= 0 || remainingDue <= 0.01) {
      return PurchasePaymentStatus.paid;
    }
    if (paidAmount > 0.01) {
      return PurchasePaymentStatus.partiallyPaid;
    }
    return PurchasePaymentStatus.unpaid;
  }

  double get paymentProgress =>
      netTotal <= 0 ? 1.0 : (paidAmount / netTotal).clamp(0.0, 1.0);

  bool get isPaymentOverdue {
    final due = dueDate;
    if (status != PurchaseInvoiceStatus.posted ||
        remainingDue <= 0.01 ||
        due == null) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    return dueDay.isBefore(today);
  }

  int get overdueDays {
    final due = dueDate;
    if (!isPaymentOverdue || due == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    return today.difference(dueDay).inDays;
  }

  double? get paperVariance =>
      paperInvoiceTotal == null ? null : netTotal - paperInvoiceTotal!;

  bool get hasPaperVariance =>
      paperVariance != null && paperVariance!.abs() > 0.05;

  int get priceAlertsCount => lines.where((l) => l.hasPriceIncrease).length;

  int get sellingPriceChangesCount =>
      lines.where((l) => l.hasSellingPriceChanged).length;

  int get belowCostCount => lines.where((l) => l.isSellingBelowCost).length;

  PurchaseInvoice copyWith({
    String? id,
    int? sequenceNumber,
    String? supplierInvoiceNumber,
    bool clearSupplierInvoiceNumber = false,
    double? paperInvoiceTotal,
    bool clearPaperInvoiceTotal = false,
    String? supplierId,
    String? supplierCodeSnapshot,
    String? supplierNameSnapshot,
    String? warehouseId,
    String? warehouseNameSnapshot,
    DateTime? invoiceDate,
    DateTime? dueDate,
    bool clearDueDate = false,
    PurchaseInvoiceStatus? status,
    HeaderDiscountType? headerDiscountType,
    double? headerDiscountValue,
    PurchasePaymentMethod? paymentMethod,
    double? paidAmount,
    List<String>? linkedPurchaseOrderIds,
    List<String>? linkedPurchaseOrderCodes,
    List<String>? linkedGrnIds,
    List<String>? linkedGrnCodes,
    List<String>? linkedReturnIds,
    List<String>? linkedReturnCodes,
    String? autoGrnCode,
    bool? isStockPosted,
    String? notes,
    List<PurchaseInvoiceLine>? lines,
    String? createdBy,
    DateTime? postedAt,
    String? postedBy,
    String? cancellationReason,
  }) {
    return PurchaseInvoice(
      id: id ?? this.id,
      sequenceNumber: sequenceNumber ?? this.sequenceNumber,
      supplierInvoiceNumber: clearSupplierInvoiceNumber
          ? null
          : (supplierInvoiceNumber ?? this.supplierInvoiceNumber),
      paperInvoiceTotal: clearPaperInvoiceTotal
          ? null
          : (paperInvoiceTotal ?? this.paperInvoiceTotal),
      supplierId: supplierId ?? this.supplierId,
      supplierCodeSnapshot: supplierCodeSnapshot ?? this.supplierCodeSnapshot,
      supplierNameSnapshot: supplierNameSnapshot ?? this.supplierNameSnapshot,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseNameSnapshot:
          warehouseNameSnapshot ?? this.warehouseNameSnapshot,
      invoiceDate: invoiceDate ?? this.invoiceDate,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      status: status ?? this.status,
      headerDiscountType: headerDiscountType ?? this.headerDiscountType,
      headerDiscountValue: headerDiscountValue ?? this.headerDiscountValue,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paidAmount: paidAmount ?? this.paidAmount,
      linkedPurchaseOrderIds:
          linkedPurchaseOrderIds ?? this.linkedPurchaseOrderIds,
      linkedPurchaseOrderCodes:
          linkedPurchaseOrderCodes ?? this.linkedPurchaseOrderCodes,
      linkedGrnIds: linkedGrnIds ?? this.linkedGrnIds,
      linkedGrnCodes: linkedGrnCodes ?? this.linkedGrnCodes,
      linkedReturnIds: linkedReturnIds ?? this.linkedReturnIds,
      linkedReturnCodes: linkedReturnCodes ?? this.linkedReturnCodes,
      autoGrnCode: autoGrnCode ?? this.autoGrnCode,
      isStockPosted: isStockPosted ?? this.isStockPosted,
      notes: notes ?? this.notes,
      lines: lines ?? this.lines,
      createdBy: createdBy ?? this.createdBy,
      postedAt: postedAt ?? this.postedAt,
      postedBy: postedBy ?? this.postedBy,
      cancellationReason: cancellationReason ?? this.cancellationReason,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sequenceNumber': sequenceNumber,
        'supplierInvoiceNumber': supplierInvoiceNumber,
        'paperInvoiceTotal': paperInvoiceTotal,
        'supplierId': supplierId,
        'supplierCodeSnapshot': supplierCodeSnapshot,
        'supplierNameSnapshot': supplierNameSnapshot,
        'warehouseId': warehouseId,
        'warehouseNameSnapshot': warehouseNameSnapshot,
        'invoiceDate': invoiceDate.toIso8601String(),
        'dueDate': dueDate?.toIso8601String(),
        'status': status.name,
        'headerDiscountType': headerDiscountType.name,
        'headerDiscountValue': headerDiscountValue,
        'paymentMethod': paymentMethod.name,
        'paidAmount': paidAmount,
        'linkedPurchaseOrderIds': linkedPurchaseOrderIds,
        'linkedPurchaseOrderCodes': linkedPurchaseOrderCodes,
        'linkedGrnIds': linkedGrnIds,
        'linkedGrnCodes': linkedGrnCodes,
        'linkedReturnIds': linkedReturnIds,
        'linkedReturnCodes': linkedReturnCodes,
        'autoGrnCode': autoGrnCode,
        'isStockPosted': isStockPosted,
        'notes': notes,
        'lines': lines.map((l) => l.toJson()).toList(),
        'createdBy': createdBy,
        'postedAt': postedAt?.toIso8601String(),
        'postedBy': postedBy,
        'cancellationReason': cancellationReason,
      };

  factory PurchaseInvoice.fromJson(Map<String, dynamic> json) {
    return PurchaseInvoice(
      id: json['id'] as String,
      sequenceNumber: json['sequenceNumber'] as int,
      supplierInvoiceNumber: json['supplierInvoiceNumber'] as String?,
      paperInvoiceTotal: (json['paperInvoiceTotal'] as num?)?.toDouble(),
      supplierId: json['supplierId'] as String,
      supplierCodeSnapshot: json['supplierCodeSnapshot'] as String,
      supplierNameSnapshot: json['supplierNameSnapshot'] as String,
      warehouseId: json['warehouseId'] as String,
      warehouseNameSnapshot: json['warehouseNameSnapshot'] as String,
      invoiceDate: DateTime.parse(json['invoiceDate'] as String),
      dueDate: json['dueDate'] != null
          ? DateTime.parse(json['dueDate'] as String)
          : null,
      status: PurchaseInvoiceStatus.values.byName(json['status'] as String),
      headerDiscountType: HeaderDiscountType.values.byName(
        json['headerDiscountType'] as String? ?? HeaderDiscountType.percent.name,
      ),
      headerDiscountValue:
          (json['headerDiscountValue'] as num?)?.toDouble() ?? 0,
      paymentMethod: PurchasePaymentMethod.values.byName(
        json['paymentMethod'] as String? ?? PurchasePaymentMethod.credit.name,
      ),
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
      linkedPurchaseOrderIds:
          (json['linkedPurchaseOrderIds'] as List<dynamic>? ?? const [])
              .cast<String>(),
      linkedPurchaseOrderCodes:
          (json['linkedPurchaseOrderCodes'] as List<dynamic>? ?? const [])
              .cast<String>(),
      linkedGrnIds: (json['linkedGrnIds'] as List<dynamic>? ?? const [])
          .cast<String>(),
      linkedGrnCodes: (json['linkedGrnCodes'] as List<dynamic>? ?? const [])
          .cast<String>(),
      linkedReturnIds: (json['linkedReturnIds'] as List<dynamic>? ?? const [])
          .cast<String>(),
      linkedReturnCodes:
          (json['linkedReturnCodes'] as List<dynamic>? ?? const [])
              .cast<String>(),
      autoGrnCode: json['autoGrnCode'] as String?,
      isStockPosted: json['isStockPosted'] as bool? ?? false,
      notes: json['notes'] as String? ?? '',
      lines: (json['lines'] as List<dynamic>? ?? const [])
          .map((e) => PurchaseInvoiceLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdBy: json['createdBy'] as String? ?? 'طارق إبراهيم',
      postedAt: json['postedAt'] != null
          ? DateTime.parse(json['postedAt'] as String)
          : null,
      postedBy: json['postedBy'] as String?,
      cancellationReason: json['cancellationReason'] as String?,
    );
  }
}
