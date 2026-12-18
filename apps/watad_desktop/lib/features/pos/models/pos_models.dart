import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum PosMode {
  sale('بيع نقدي / مبيعات'),
  returnMode('إرجاع بضاعة — مرتجع');

  const PosMode(this.labelAr);
  final String labelAr;
}

enum PosPaymentMethod {
  cash('نقدي'),
  card('فيزا / بطاقة'),
  mixed('مختلط: نقدي + فيزا'),
  credit('آجل على حساب العميل');

  const PosPaymentMethod(this.labelAr);
  final String labelAr;
}

enum PosShiftStatus {
  open('مفتوحة'),
  closed('مغلقة');

  const PosShiftStatus(this.labelAr);
  final String labelAr;
}

@immutable
class PosShift {
  const PosShift({
    required this.id,
    required this.shiftNumber,
    required this.cashierUserId,
    required this.cashierName,
    this.terminalName = 'كاشير 1 — الصالة الرئيسية',
    required this.warehouseId,
    required this.warehouseName,
    required this.openedAt,
    this.closedAt,
    this.status = PosShiftStatus.open,
    required this.openingFloat,
    this.totalCashSales = 0,
    this.totalCardSales = 0,
    this.totalCreditSales = 0,
    this.totalCashReturns = 0,
    this.salesCount = 0,
    this.returnsCount = 0,
    this.actualClosingCash,
    this.closingNotes,
  });

  final String id;
  final int shiftNumber;
  final String cashierUserId;
  final String cashierName;
  final String terminalName;
  final String warehouseId;
  final String warehouseName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final PosShiftStatus status;
  final double openingFloat;
  final double totalCashSales;
  final double totalCardSales;
  final double totalCreditSales;
  final double totalCashReturns;
  final int salesCount;
  final int returnsCount;
  final double? actualClosingCash;
  final String? closingNotes;

  String get code => 'SH-${shiftNumber.toString().padLeft(4, '0')}';

  double get expectedDrawerCash =>
      openingFloat + totalCashSales - totalCashReturns;

  double get grossSalesTotal =>
      totalCashSales + totalCardSales + totalCreditSales;

  double get netSalesTotal => grossSalesTotal - totalCashReturns;

  double? get cashVariance =>
      actualClosingCash == null ? null : actualClosingCash! - expectedDrawerCash;

  PosShift copyWith({
    String? id,
    int? shiftNumber,
    String? cashierUserId,
    String? cashierName,
    String? terminalName,
    String? warehouseId,
    String? warehouseName,
    DateTime? openedAt,
    DateTime? closedAt,
    PosShiftStatus? status,
    double? openingFloat,
    double? totalCashSales,
    double? totalCardSales,
    double? totalCreditSales,
    double? totalCashReturns,
    int? salesCount,
    int? returnsCount,
    double? actualClosingCash,
    String? closingNotes,
  }) {
    return PosShift(
      id: id ?? this.id,
      shiftNumber: shiftNumber ?? this.shiftNumber,
      cashierUserId: cashierUserId ?? this.cashierUserId,
      cashierName: cashierName ?? this.cashierName,
      terminalName: terminalName ?? this.terminalName,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseName: warehouseName ?? this.warehouseName,
      openedAt: openedAt ?? this.openedAt,
      closedAt: closedAt ?? this.closedAt,
      status: status ?? this.status,
      openingFloat: openingFloat ?? this.openingFloat,
      totalCashSales: totalCashSales ?? this.totalCashSales,
      totalCardSales: totalCardSales ?? this.totalCardSales,
      totalCreditSales: totalCreditSales ?? this.totalCreditSales,
      totalCashReturns: totalCashReturns ?? this.totalCashReturns,
      salesCount: salesCount ?? this.salesCount,
      returnsCount: returnsCount ?? this.returnsCount,
      actualClosingCash: actualClosingCash ?? this.actualClosingCash,
      closingNotes: closingNotes ?? this.closingNotes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'shiftNumber': shiftNumber,
        'cashierUserId': cashierUserId,
        'cashierName': cashierName,
        'terminalName': terminalName,
        'warehouseId': warehouseId,
        'warehouseName': warehouseName,
        'openedAt': openedAt.toIso8601String(),
        'closedAt': closedAt?.toIso8601String(),
        'status': status.name,
        'openingFloat': openingFloat,
        'totalCashSales': totalCashSales,
        'totalCardSales': totalCardSales,
        'totalCreditSales': totalCreditSales,
        'totalCashReturns': totalCashReturns,
        'salesCount': salesCount,
        'returnsCount': returnsCount,
        'actualClosingCash': actualClosingCash,
        'closingNotes': closingNotes,
      };

  factory PosShift.fromJson(Map<String, dynamic> json) => PosShift(
        id: json['id'] as String,
        shiftNumber: json['shiftNumber'] as int,
        cashierUserId: json['cashierUserId'] as String,
        cashierName: json['cashierName'] as String,
        terminalName:
            json['terminalName'] as String? ?? 'كاشير 1 — الصالة الرئيسية',
        warehouseId: json['warehouseId'] as String,
        warehouseName: json['warehouseName'] as String,
        openedAt: DateTime.parse(json['openedAt'] as String),
        closedAt: json['closedAt'] != null
            ? DateTime.parse(json['closedAt'] as String)
            : null,
        status: PosShiftStatus.values.byName(
          json['status'] as String? ?? PosShiftStatus.open.name,
        ),
        openingFloat: (json['openingFloat'] as num).toDouble(),
        totalCashSales: (json['totalCashSales'] as num?)?.toDouble() ?? 0,
        totalCardSales: (json['totalCardSales'] as num?)?.toDouble() ?? 0,
        totalCreditSales: (json['totalCreditSales'] as num?)?.toDouble() ?? 0,
        totalCashReturns: (json['totalCashReturns'] as num?)?.toDouble() ?? 0,
        salesCount: json['salesCount'] as int? ?? 0,
        returnsCount: json['returnsCount'] as int? ?? 0,
        actualClosingCash: (json['actualClosingCash'] as num?)?.toDouble(),
        closingNotes: json['closingNotes'] as String?,
      );
}

@immutable
class PosCartLine {
  const PosCartLine({
    required this.lineId,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.barcodeScanned,
    this.flavorLabel,
    required this.unitId,
    required this.unitName,
    required this.conversionFactor,
    required this.qty,
    required this.unitPrice,
    required this.originalCatalogPrice,
    this.lineDiscountAmount = 0,
    required this.costSnapshot,
    this.isScaleItem = false,
    this.sourceReceiptLineId,
    this.maxReturnableQtySnapshot,
    this.promoQtyApplied = 0,
    this.regularQtyApplied = 0,
    this.promoCampaignName,
    this.promoCampaignCode,
    this.promoUnitPrice,
    this.promoSavings = 0,
    this.promoMinQtyMissing = 0,
  });

  final String lineId;
  final String productId;
  final String productCode;
  final String productName;
  final String? barcodeScanned;
  final String? flavorLabel;
  final String unitId;
  final String unitName;
  final double conversionFactor;
  final double qty;
  final double unitPrice;
  final double originalCatalogPrice;
  final double lineDiscountAmount;
  final double costSnapshot;
  final bool isScaleItem;
  final String? sourceReceiptLineId;
  final double? maxReturnableQtySnapshot;
  final double promoQtyApplied;
  final double regularQtyApplied;
  final String? promoCampaignName;
  final String? promoCampaignCode;
  final double? promoUnitPrice;
  final double promoSavings;
  final double promoMinQtyMissing;

  bool get isPromoApplied => promoQtyApplied > 0 && promoSavings > 0.001;
  bool get isSplitPromoPricing => promoQtyApplied > 0 && regularQtyApplied > 0;

  double get grossLineTotal {
    if (isPromoApplied && promoUnitPrice != null) {
      return (promoQtyApplied * promoUnitPrice!) +
          (regularQtyApplied * originalCatalogPrice);
    }
    return qty * unitPrice;
  }

  double get netLineTotal => math.max(0.0, grossLineTotal - lineDiscountAmount);
  double get totalBasePieces => qty * conversionFactor;
  bool get exceedsReturnLimit =>
      maxReturnableQtySnapshot != null &&
      qty > maxReturnableQtySnapshot! + 0.001;

  PosCartLine copyWith({
    String? lineId,
    String? productId,
    String? productCode,
    String? productName,
    String? barcodeScanned,
    String? flavorLabel,
    String? unitId,
    String? unitName,
    double? conversionFactor,
    double? qty,
    double? unitPrice,
    double? originalCatalogPrice,
    double? lineDiscountAmount,
    double? costSnapshot,
    bool? isScaleItem,
    String? sourceReceiptLineId,
    double? maxReturnableQtySnapshot,
    double? promoQtyApplied,
    double? regularQtyApplied,
    String? promoCampaignName,
    String? promoCampaignCode,
    double? promoUnitPrice,
    double? promoSavings,
    double? promoMinQtyMissing,
    bool clearPromo = false,
  }) {
    return PosCartLine(
      lineId: lineId ?? this.lineId,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      barcodeScanned: barcodeScanned ?? this.barcodeScanned,
      flavorLabel: flavorLabel ?? this.flavorLabel,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      conversionFactor: conversionFactor ?? this.conversionFactor,
      qty: qty ?? this.qty,
      unitPrice: unitPrice ?? this.unitPrice,
      originalCatalogPrice: originalCatalogPrice ?? this.originalCatalogPrice,
      lineDiscountAmount: lineDiscountAmount ?? this.lineDiscountAmount,
      costSnapshot: costSnapshot ?? this.costSnapshot,
      isScaleItem: isScaleItem ?? this.isScaleItem,
      sourceReceiptLineId: sourceReceiptLineId ?? this.sourceReceiptLineId,
      maxReturnableQtySnapshot:
          maxReturnableQtySnapshot ?? this.maxReturnableQtySnapshot,
      promoQtyApplied:
          clearPromo ? 0 : (promoQtyApplied ?? this.promoQtyApplied),
      regularQtyApplied:
          clearPromo ? 0 : (regularQtyApplied ?? this.regularQtyApplied),
      promoCampaignName:
          clearPromo ? null : (promoCampaignName ?? this.promoCampaignName),
      promoCampaignCode:
          clearPromo ? null : (promoCampaignCode ?? this.promoCampaignCode),
      promoUnitPrice:
          clearPromo ? null : (promoUnitPrice ?? this.promoUnitPrice),
      promoSavings: clearPromo ? 0 : (promoSavings ?? this.promoSavings),
      promoMinQtyMissing:
          clearPromo ? 0 : (promoMinQtyMissing ?? this.promoMinQtyMissing),
    );
  }

  Map<String, dynamic> toJson() => {
        'lineId': lineId,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'barcodeScanned': barcodeScanned,
        'flavorLabel': flavorLabel,
        'unitId': unitId,
        'unitName': unitName,
        'conversionFactor': conversionFactor,
        'qty': qty,
        'unitPrice': unitPrice,
        'originalCatalogPrice': originalCatalogPrice,
        'lineDiscountAmount': lineDiscountAmount,
        'costSnapshot': costSnapshot,
        'isScaleItem': isScaleItem,
        'sourceReceiptLineId': sourceReceiptLineId,
        'maxReturnableQtySnapshot': maxReturnableQtySnapshot,
        'promoQtyApplied': promoQtyApplied,
        'regularQtyApplied': regularQtyApplied,
        'promoCampaignName': promoCampaignName,
        'promoCampaignCode': promoCampaignCode,
        'promoUnitPrice': promoUnitPrice,
        'promoSavings': promoSavings,
        'promoMinQtyMissing': promoMinQtyMissing,
      };

  factory PosCartLine.fromJson(Map<String, dynamic> json) => PosCartLine(
        lineId: json['lineId'] as String,
        productId: json['productId'] as String,
        productCode: json['productCode'] as String,
        productName: json['productName'] as String,
        barcodeScanned: json['barcodeScanned'] as String?,
        flavorLabel: json['flavorLabel'] as String?,
        unitId: json['unitId'] as String,
        unitName: json['unitName'] as String,
        conversionFactor: (json['conversionFactor'] as num).toDouble(),
        qty: (json['qty'] as num).toDouble(),
        unitPrice: (json['unitPrice'] as num).toDouble(),
        originalCatalogPrice: (json['originalCatalogPrice'] as num).toDouble(),
        lineDiscountAmount:
            (json['lineDiscountAmount'] as num?)?.toDouble() ?? 0,
        costSnapshot: (json['costSnapshot'] as num).toDouble(),
        isScaleItem: json['isScaleItem'] as bool? ?? false,
        sourceReceiptLineId: json['sourceReceiptLineId'] as String?,
        maxReturnableQtySnapshot:
            (json['maxReturnableQtySnapshot'] as num?)?.toDouble(),
        promoQtyApplied: (json['promoQtyApplied'] as num?)?.toDouble() ?? 0,
        regularQtyApplied: (json['regularQtyApplied'] as num?)?.toDouble() ?? 0,
        promoCampaignName: json['promoCampaignName'] as String?,
        promoCampaignCode: json['promoCampaignCode'] as String?,
        promoUnitPrice: (json['promoUnitPrice'] as num?)?.toDouble(),
        promoSavings: (json['promoSavings'] as num?)?.toDouble() ?? 0,
        promoMinQtyMissing:
            (json['promoMinQtyMissing'] as num?)?.toDouble() ?? 0,
      );
}

@immutable
class PosActiveCart {
  const PosActiveCart({
    this.lines = const [],
    this.selectedLineId,
    this.customerId,
    this.customerName = 'عميل نقدي (عابر)',
    this.discountValue = 0,
    this.discountIsPercent = false,
    this.returnReason = 'استبدال / تغيير رأي',
    this.linkedSaleReceiptId,
    this.linkedSaleReceiptCode,
  });

  final List<PosCartLine> lines;
  final String? selectedLineId;
  final String? customerId;
  final String customerName;
  final double discountValue;
  final bool discountIsPercent;
  final String returnReason;
  final String? linkedSaleReceiptId;
  final String? linkedSaleReceiptCode;

  double get subtotal => lines.fold(0.0, (sum, l) => sum + l.netLineTotal);

  double get discountAmount {
    if (discountValue <= 0 || subtotal <= 0) return 0;
    if (discountIsPercent) {
      return (subtotal * (discountValue.clamp(0.0, 100.0) / 100.0))
          .clamp(0.0, subtotal);
    }
    return discountValue.clamp(0.0, subtotal);
  }

  double get netTotal => math.max(0.0, subtotal - discountAmount);

  double get totalPiecesCount =>
      lines.fold(0.0, (sum, l) => sum + l.qty);

  double get totalPromoSavings =>
      lines.fold(0.0, (sum, l) => sum + l.promoSavings);

  PosCartLine? get selectedLine {
    if (lines.isEmpty) return null;
    if (selectedLineId != null) {
      for (final l in lines) {
        if (l.lineId == selectedLineId) return l;
      }
    }
    return lines.last;
  }

  PosActiveCart copyWith({
    List<PosCartLine>? lines,
    String? selectedLineId,
    bool clearSelectedLine = false,
    String? customerId,
    bool clearCustomer = false,
    String? customerName,
    double? discountValue,
    bool? discountIsPercent,
    String? returnReason,
    String? linkedSaleReceiptId,
    String? linkedSaleReceiptCode,
    bool clearLinkedReceipt = false,
  }) {
    return PosActiveCart(
      lines: lines ?? this.lines,
      selectedLineId:
          clearSelectedLine ? null : (selectedLineId ?? this.selectedLineId),
      customerId: clearCustomer ? null : (customerId ?? this.customerId),
      customerName: clearCustomer
          ? 'عميل نقدي (عابر)'
          : (customerName ?? this.customerName),
      discountValue: discountValue ?? this.discountValue,
      discountIsPercent: discountIsPercent ?? this.discountIsPercent,
      returnReason: returnReason ?? this.returnReason,
      linkedSaleReceiptId: clearLinkedReceipt
          ? null
          : (linkedSaleReceiptId ?? this.linkedSaleReceiptId),
      linkedSaleReceiptCode: clearLinkedReceipt
          ? null
          : (linkedSaleReceiptCode ?? this.linkedSaleReceiptCode),
    );
  }
}

@immutable
class PosHeldCart {
  const PosHeldCart({
    required this.id,
    required this.label,
    required this.heldAt,
    required this.mode,
    this.customerId,
    this.customerName,
    required this.lines,
    this.cartDiscountValue = 0,
    this.cartDiscountIsPercent = false,
    this.note,
    this.linkedSaleReceiptId,
    this.linkedSaleReceiptCode,
  });

  final String id;
  final String label;
  final DateTime heldAt;
  final PosMode mode;
  final String? customerId;
  final String? customerName;
  final List<PosCartLine> lines;
  final double cartDiscountValue;
  final bool cartDiscountIsPercent;
  final String? note;
  final String? linkedSaleReceiptId;
  final String? linkedSaleReceiptCode;

  double get subtotal => lines.fold(0.0, (s, l) => s + l.netLineTotal);

  double get discountAmount {
    if (cartDiscountValue <= 0 || subtotal <= 0) return 0;
    if (cartDiscountIsPercent) {
      return (subtotal * (cartDiscountValue.clamp(0.0, 100.0) / 100.0))
          .clamp(0.0, subtotal);
    }
    return cartDiscountValue.clamp(0.0, subtotal);
  }

  double get netTotal => math.max(0.0, subtotal - discountAmount);
}

@immutable
class PosTransaction {
  const PosTransaction({
    required this.id,
    required this.sequenceNumber,
    required this.shiftId,
    required this.mode,
    required this.timestamp,
    required this.cashierName,
    required this.warehouseId,
    this.customerId,
    this.customerName = 'عميل نقدي (عابر)',
    required this.paymentMethod,
    required this.lines,
    required this.subtotal,
    required this.discountAmount,
    required this.netTotal,
    required this.amountTendered,
    required this.changeGiven,
    this.returnReason,
    this.cashAmount = 0,
    this.cardAmount = 0,
    this.creditAmount = 0,
    this.linkedSaleReceiptId,
    this.linkedSaleReceiptCode,
    this.returnedQtyByLineId = const {},
  });

  final String id;
  final int sequenceNumber;
  final String shiftId;
  final PosMode mode;
  final DateTime timestamp;
  final String cashierName;
  final String warehouseId;
  final String? customerId;
  final String customerName;
  final PosPaymentMethod paymentMethod;
  final List<PosCartLine> lines;
  final double subtotal;
  final double discountAmount;
  final double netTotal;
  final double amountTendered;
  final double changeGiven;
  final String? returnReason;
  final double cashAmount;
  final double cardAmount;
  final double creditAmount;
  final String? linkedSaleReceiptId;
  final String? linkedSaleReceiptCode;
  final Map<String, double> returnedQtyByLineId;

  String get code {
    final prefix = mode == PosMode.sale ? 'POS' : 'PRN';
    return '$prefix${sequenceNumber.toString().padLeft(9, '0')}';
  }

  double remainingReturnableQtyForLine(PosCartLine line) {
    final alreadyReturned = returnedQtyByLineId[line.lineId] ?? 0.0;
    return math.max(0.0, line.qty - alreadyReturned);
  }

  double get totalPromoSavings =>
      lines.fold(0.0, (sum, l) => sum + l.promoSavings);

  bool get hasReturnableItems =>
      mode == PosMode.sale &&
      lines.any((l) => remainingReturnableQtyForLine(l) > 0.001);

  PosTransaction copyWith({
    Map<String, double>? returnedQtyByLineId,
  }) {
    return PosTransaction(
      id: id,
      sequenceNumber: sequenceNumber,
      shiftId: shiftId,
      mode: mode,
      timestamp: timestamp,
      cashierName: cashierName,
      warehouseId: warehouseId,
      customerId: customerId,
      customerName: customerName,
      paymentMethod: paymentMethod,
      lines: lines,
      subtotal: subtotal,
      discountAmount: discountAmount,
      netTotal: netTotal,
      amountTendered: amountTendered,
      changeGiven: changeGiven,
      returnReason: returnReason,
      cashAmount: cashAmount,
      cardAmount: cardAmount,
      creditAmount: creditAmount,
      linkedSaleReceiptId: linkedSaleReceiptId,
      linkedSaleReceiptCode: linkedSaleReceiptCode,
      returnedQtyByLineId: returnedQtyByLineId ?? this.returnedQtyByLineId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sequenceNumber': sequenceNumber,
        'shiftId': shiftId,
        'mode': mode.name,
        'timestamp': timestamp.toIso8601String(),
        'cashierName': cashierName,
        'warehouseId': warehouseId,
        'customerId': customerId,
        'customerName': customerName,
        'paymentMethod': paymentMethod.name,
        'lines': [for (final l in lines) l.toJson()],
        'subtotal': subtotal,
        'discountAmount': discountAmount,
        'netTotal': netTotal,
        'amountTendered': amountTendered,
        'changeGiven': changeGiven,
        'returnReason': returnReason,
        'cashAmount': cashAmount,
        'cardAmount': cardAmount,
        'creditAmount': creditAmount,
        'linkedSaleReceiptId': linkedSaleReceiptId,
        'linkedSaleReceiptCode': linkedSaleReceiptCode,
        'returnedQtyByLineId': returnedQtyByLineId,
      };

  factory PosTransaction.fromJson(Map<String, dynamic> json) {
    final rawRetMap = json['returnedQtyByLineId'] as Map<String, dynamic>?;
    return PosTransaction(
      id: json['id'] as String,
      sequenceNumber: json['sequenceNumber'] as int,
      shiftId: json['shiftId'] as String,
      mode: PosMode.values.byName(json['mode'] as String),
      timestamp: DateTime.parse(json['timestamp'] as String),
      cashierName: json['cashierName'] as String,
      warehouseId: json['warehouseId'] as String,
      customerId: json['customerId'] as String?,
      customerName: json['customerName'] as String? ?? 'عميل نقدي (عابر)',
      paymentMethod:
          PosPaymentMethod.values.byName(json['paymentMethod'] as String),
      lines: [
        for (final l in (json['lines'] as List<dynamic>))
          PosCartLine.fromJson(l as Map<String, dynamic>),
      ],
      subtotal: (json['subtotal'] as num).toDouble(),
      discountAmount: (json['discountAmount'] as num).toDouble(),
      netTotal: (json['netTotal'] as num).toDouble(),
      amountTendered: (json['amountTendered'] as num).toDouble(),
      changeGiven: (json['changeGiven'] as num).toDouble(),
      returnReason: json['returnReason'] as String?,
      cashAmount: (json['cashAmount'] as num?)?.toDouble() ?? 0,
      cardAmount: (json['cardAmount'] as num?)?.toDouble() ?? 0,
      creditAmount: (json['creditAmount'] as num?)?.toDouble() ?? 0,
      linkedSaleReceiptId: json['linkedSaleReceiptId'] as String?,
      linkedSaleReceiptCode: json['linkedSaleReceiptCode'] as String?,
      returnedQtyByLineId: rawRetMap == null
          ? const {}
          : {
              for (final e in rawRetMap.entries)
                e.key: (e.value as num).toDouble(),
            },
    );
  }
}
