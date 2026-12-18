import 'package:flutter/foundation.dart';

import '../../master_data/models/master_data_models.dart';

/// Lifecycle status for inter-warehouse stock transfer documents (`TRN...`).
enum WarehouseTransferStatus {
  draft('مسودة', MasterSemanticColor.amber),
  posted('معتمد ومرحل', MasterSemanticColor.emerald),
  cancelled('ملغي', MasterSemanticColor.rose);

  const WarehouseTransferStatus(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Line item inside an inter-warehouse [WarehouseTransfer].
@immutable
class WarehouseTransferLine {
  const WarehouseTransferLine({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.barcode = '',
    required this.unitName,
    this.availableSourceStockAtEntry = 0.0,
    required this.quantity,
    required this.unitCostSnapshot,
    this.lineNotes,
  });

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String barcode;
  final String unitName;
  final double availableSourceStockAtEntry;
  final double quantity;
  final double unitCostSnapshot;
  final String? lineNotes;

  double get lineCostTotal => quantity * unitCostSnapshot;

  WarehouseTransferLine copyWith({
    String? id,
    String? productId,
    String? productCode,
    String? productName,
    String? barcode,
    String? unitName,
    double? availableSourceStockAtEntry,
    double? quantity,
    double? unitCostSnapshot,
    String? lineNotes,
    bool clearLineNotes = false,
  }) {
    return WarehouseTransferLine(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      barcode: barcode ?? this.barcode,
      unitName: unitName ?? this.unitName,
      availableSourceStockAtEntry:
          availableSourceStockAtEntry ?? this.availableSourceStockAtEntry,
      quantity: quantity ?? this.quantity,
      unitCostSnapshot: unitCostSnapshot ?? this.unitCostSnapshot,
      lineNotes: clearLineNotes ? null : (lineNotes ?? this.lineNotes),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'barcode': barcode,
        'unitName': unitName,
        'availableSourceStockAtEntry': availableSourceStockAtEntry,
        'quantity': quantity,
        'unitCostSnapshot': unitCostSnapshot,
        'lineNotes': lineNotes,
      };

  factory WarehouseTransferLine.fromJson(Map<String, dynamic> json) {
    return WarehouseTransferLine(
      id: json['id'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      barcode: json['barcode'] as String? ?? '',
      unitName: json['unitName'] as String,
      availableSourceStockAtEntry:
          (json['availableSourceStockAtEntry'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num).toDouble(),
      unitCostSnapshot: (json['unitCostSnapshot'] as num).toDouble(),
      lineNotes: json['lineNotes'] as String?,
    );
  }
}

/// Immutable Inter-Warehouse Stock Transfer document (`TRN000000001`).
@immutable
class WarehouseTransfer {
  const WarehouseTransfer({
    required this.id,
    required this.code,
    required this.transferDate,
    required this.sourceWarehouseId,
    required this.sourceWarehouseName,
    required this.destinationWarehouseId,
    required this.destinationWarehouseName,
    this.status = WarehouseTransferStatus.draft,
    this.referenceNumber,
    this.notes,
    this.lines = const [],
    required this.createdBy,
    this.postedBy,
    this.postedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String code;
  final DateTime transferDate;
  final String sourceWarehouseId;
  final String sourceWarehouseName;
  final String destinationWarehouseId;
  final String destinationWarehouseName;
  final WarehouseTransferStatus status;
  final String? referenceNumber;
  final String? notes;
  final List<WarehouseTransferLine> lines;
  final String createdBy;
  final String? postedBy;
  final DateTime? postedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  static String formatCode(int seq) =>
      'TRN${seq.toString().padLeft(9, '0')}';

  int get totalLines => lines.length;
  double get totalQty => lines.fold<double>(0.0, (s, l) => s + l.quantity);
  double get totalCostValue =>
      lines.fold<double>(0.0, (s, l) => s + l.lineCostTotal);

  WarehouseTransfer copyWith({
    String? id,
    String? code,
    DateTime? transferDate,
    String? sourceWarehouseId,
    String? sourceWarehouseName,
    String? destinationWarehouseId,
    String? destinationWarehouseName,
    WarehouseTransferStatus? status,
    String? referenceNumber,
    bool clearReferenceNumber = false,
    String? notes,
    bool clearNotes = false,
    List<WarehouseTransferLine>? lines,
    String? createdBy,
    String? postedBy,
    bool clearPostedBy = false,
    DateTime? postedAt,
    bool clearPostedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WarehouseTransfer(
      id: id ?? this.id,
      code: code ?? this.code,
      transferDate: transferDate ?? this.transferDate,
      sourceWarehouseId: sourceWarehouseId ?? this.sourceWarehouseId,
      sourceWarehouseName: sourceWarehouseName ?? this.sourceWarehouseName,
      destinationWarehouseId:
          destinationWarehouseId ?? this.destinationWarehouseId,
      destinationWarehouseName:
          destinationWarehouseName ?? this.destinationWarehouseName,
      status: status ?? this.status,
      referenceNumber: clearReferenceNumber
          ? null
          : (referenceNumber ?? this.referenceNumber),
      notes: clearNotes ? null : (notes ?? this.notes),
      lines: lines ?? this.lines,
      createdBy: createdBy ?? this.createdBy,
      postedBy: clearPostedBy ? null : (postedBy ?? this.postedBy),
      postedAt: clearPostedAt ? null : (postedAt ?? this.postedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'transferDate': transferDate.toIso8601String(),
        'sourceWarehouseId': sourceWarehouseId,
        'sourceWarehouseName': sourceWarehouseName,
        'destinationWarehouseId': destinationWarehouseId,
        'destinationWarehouseName': destinationWarehouseName,
        'status': status.name,
        'referenceNumber': referenceNumber,
        'notes': notes,
        'lines': [for (final l in lines) l.toJson()],
        'createdBy': createdBy,
        'postedBy': postedBy,
        'postedAt': postedAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory WarehouseTransfer.fromJson(Map<String, dynamic> json) {
    return WarehouseTransfer(
      id: json['id'] as String,
      code: json['code'] as String,
      transferDate: DateTime.parse(json['transferDate'] as String),
      sourceWarehouseId: json['sourceWarehouseId'] as String,
      sourceWarehouseName: json['sourceWarehouseName'] as String,
      destinationWarehouseId: json['destinationWarehouseId'] as String,
      destinationWarehouseName: json['destinationWarehouseName'] as String,
      status: WarehouseTransferStatus.values.byName(
        json['status'] as String? ?? WarehouseTransferStatus.draft.name,
      ),
      referenceNumber: json['referenceNumber'] as String?,
      notes: json['notes'] as String?,
      lines: [
        for (final raw in (json['lines'] as List<dynamic>? ?? const []))
          WarehouseTransferLine.fromJson(raw as Map<String, dynamic>),
      ],
      createdBy: json['createdBy'] as String,
      postedBy: json['postedBy'] as String?,
      postedAt: json['postedAt'] != null
          ? DateTime.parse(json['postedAt'] as String)
          : null,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

/// Root-cause categories for stock waste / shrinkage / internal consumption.
enum WasteReason {
  expired('منتهي الصلاحية', MasterSemanticColor.rose),
  damaged('تالف / كسر', MasterSemanticColor.amber),
  storageFailure('سوء تخزين / تبريد', MasterSemanticColor.indigo),
  internalUse('استهلاك داخلي / ضيافة', MasterSemanticColor.teal),
  shrinkage('عجز / فقد غير مبرر', MasterSemanticColor.rose),
  other('أخرى', MasterSemanticColor.blue);

  const WasteReason(this.arabicLabel, this.colorKey);
  final String arabicLabel;
  final MasterSemanticColor colorKey;
}

/// Lifecycle status for waste & shrinkage adjustment documents (`WST...`).
enum WasteAdjustmentStatus {
  draft('مسودة', MasterSemanticColor.amber),
  posted('معتمد ومخصوم', MasterSemanticColor.emerald),
  cancelled('ملغي', MasterSemanticColor.rose);

  const WasteAdjustmentStatus(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Single SKU line inside a [WasteAdjustment].
@immutable
class WasteAdjustmentLine {
  const WasteAdjustmentLine({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.barcode = '',
    required this.unitName,
    this.availableStockAtEntry = 0.0,
    required this.quantity,
    required this.unitCostSnapshot,
    required this.reason,
    this.batchNumber,
    this.expiryDate,
    this.lineNotes,
  });

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String barcode;
  final String unitName;
  final double availableStockAtEntry;
  final double quantity;
  final double unitCostSnapshot;
  final WasteReason reason;
  final String? batchNumber;
  final DateTime? expiryDate;
  final String? lineNotes;

  double get lineCostTotal => quantity * unitCostSnapshot;

  WasteAdjustmentLine copyWith({
    String? id,
    String? productId,
    String? productCode,
    String? productName,
    String? barcode,
    String? unitName,
    double? availableStockAtEntry,
    double? quantity,
    double? unitCostSnapshot,
    WasteReason? reason,
    String? batchNumber,
    bool clearBatchNumber = false,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    String? lineNotes,
    bool clearLineNotes = false,
  }) {
    return WasteAdjustmentLine(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      barcode: barcode ?? this.barcode,
      unitName: unitName ?? this.unitName,
      availableStockAtEntry:
          availableStockAtEntry ?? this.availableStockAtEntry,
      quantity: quantity ?? this.quantity,
      unitCostSnapshot: unitCostSnapshot ?? this.unitCostSnapshot,
      reason: reason ?? this.reason,
      batchNumber:
          clearBatchNumber ? null : (batchNumber ?? this.batchNumber),
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      lineNotes: clearLineNotes ? null : (lineNotes ?? this.lineNotes),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'barcode': barcode,
        'unitName': unitName,
        'availableStockAtEntry': availableStockAtEntry,
        'quantity': quantity,
        'unitCostSnapshot': unitCostSnapshot,
        'reason': reason.name,
        'batchNumber': batchNumber,
        'expiryDate': expiryDate?.toIso8601String(),
        'lineNotes': lineNotes,
      };

  factory WasteAdjustmentLine.fromJson(Map<String, dynamic> json) {
    return WasteAdjustmentLine(
      id: json['id'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      barcode: json['barcode'] as String? ?? '',
      unitName: json['unitName'] as String,
      availableStockAtEntry:
          (json['availableStockAtEntry'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num).toDouble(),
      unitCostSnapshot: (json['unitCostSnapshot'] as num).toDouble(),
      reason: WasteReason.values.byName(
        json['reason'] as String? ?? WasteReason.damaged.name,
      ),
      batchNumber: json['batchNumber'] as String?,
      expiryDate: json['expiryDate'] != null
          ? DateTime.parse(json['expiryDate'] as String)
          : null,
      lineNotes: json['lineNotes'] as String?,
    );
  }
}

/// Immutable Stock Waste / Damage Adjustment document (`WST000000001`).
@immutable
class WasteAdjustment {
  const WasteAdjustment({
    required this.id,
    required this.code,
    required this.adjustmentDate,
    required this.warehouseId,
    required this.warehouseName,
    this.defaultReason = WasteReason.damaged,
    this.status = WasteAdjustmentStatus.draft,
    this.notes,
    this.lines = const [],
    required this.createdBy,
    this.postedBy,
    this.postedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String code;
  final DateTime adjustmentDate;
  final String warehouseId;
  final String warehouseName;
  final WasteReason defaultReason;
  final WasteAdjustmentStatus status;
  final String? notes;
  final List<WasteAdjustmentLine> lines;
  final String createdBy;
  final String? postedBy;
  final DateTime? postedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  static String formatCode(int seq) =>
      'WST${seq.toString().padLeft(9, '0')}';

  int get totalLines => lines.length;
  double get totalQty => lines.fold<double>(0.0, (s, l) => s + l.quantity);
  double get totalCostLoss =>
      lines.fold<double>(0.0, (s, l) => s + l.lineCostTotal);

  WasteAdjustment copyWith({
    String? id,
    String? code,
    DateTime? adjustmentDate,
    String? warehouseId,
    String? warehouseName,
    WasteReason? defaultReason,
    WasteAdjustmentStatus? status,
    String? notes,
    bool clearNotes = false,
    List<WasteAdjustmentLine>? lines,
    String? createdBy,
    String? postedBy,
    bool clearPostedBy = false,
    DateTime? postedAt,
    bool clearPostedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WasteAdjustment(
      id: id ?? this.id,
      code: code ?? this.code,
      adjustmentDate: adjustmentDate ?? this.adjustmentDate,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseName: warehouseName ?? this.warehouseName,
      defaultReason: defaultReason ?? this.defaultReason,
      status: status ?? this.status,
      notes: clearNotes ? null : (notes ?? this.notes),
      lines: lines ?? this.lines,
      createdBy: createdBy ?? this.createdBy,
      postedBy: clearPostedBy ? null : (postedBy ?? this.postedBy),
      postedAt: clearPostedAt ? null : (postedAt ?? this.postedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'adjustmentDate': adjustmentDate.toIso8601String(),
        'warehouseId': warehouseId,
        'warehouseName': warehouseName,
        'defaultReason': defaultReason.name,
        'status': status.name,
        'notes': notes,
        'lines': [for (final l in lines) l.toJson()],
        'createdBy': createdBy,
        'postedBy': postedBy,
        'postedAt': postedAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory WasteAdjustment.fromJson(Map<String, dynamic> json) {
    return WasteAdjustment(
      id: json['id'] as String,
      code: json['code'] as String,
      adjustmentDate: DateTime.parse(json['adjustmentDate'] as String),
      warehouseId: json['warehouseId'] as String,
      warehouseName: json['warehouseName'] as String,
      defaultReason: WasteReason.values.byName(
        json['defaultReason'] as String? ?? WasteReason.damaged.name,
      ),
      status: WasteAdjustmentStatus.values.byName(
        json['status'] as String? ?? WasteAdjustmentStatus.draft.name,
      ),
      notes: json['notes'] as String?,
      lines: [
        for (final raw in (json['lines'] as List<dynamic>? ?? const []))
          WasteAdjustmentLine.fromJson(raw as Map<String, dynamic>),
      ],
      createdBy: json['createdBy'] as String,
      postedBy: json['postedBy'] as String?,
      postedAt: json['postedAt'] != null
          ? DateTime.parse(json['postedAt'] as String)
          : null,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
