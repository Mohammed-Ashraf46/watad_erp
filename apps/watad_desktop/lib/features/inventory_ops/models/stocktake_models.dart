import 'package:flutter/foundation.dart';

import '../../master_data/models/master_data_models.dart';

/// Lifecycle status of a physical barcode stocktaking session (`STK...`).
enum StocktakeStatus {
  draft('مسودة', MasterSemanticColor.amber),
  counting('جاري الجرد', MasterSemanticColor.blue),
  posted('معتمد ومرحل', MasterSemanticColor.emerald),
  cancelled('ملغي', MasterSemanticColor.rose);

  const StocktakeStatus(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Scope selector determining which SKUs are snapshotted into a stocktake.
enum StocktakeScopeType {
  fullWarehouse('المخزن بالكامل'),
  merchandiseHierarchy('قطاع / قسم / مجموعة محددة'),
  manualSelection('أصناف مختارة يدوياً');

  const StocktakeScopeType(this.labelAr);
  final String labelAr;
}

/// Single SKU count record inside a [StocktakeSession].
@immutable
class StocktakeLine {
  const StocktakeLine({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    this.barcode = '',
    required this.unitName,
    this.merchandisePath = '',
    required this.systemQtySnapshot,
    this.countedQty = 0.0,
    this.isCounted = false,
    required this.unitCostSnapshot,
    this.lineNotes,
  });

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String barcode;
  final String unitName;
  final String merchandisePath;
  final double systemQtySnapshot;
  final double countedQty;
  final bool isCounted;
  final double unitCostSnapshot;
  final String? lineNotes;

  double get varianceQty => isCounted ? (countedQty - systemQtySnapshot) : 0.0;
  double get varianceCostValue => varianceQty * unitCostSnapshot;
  bool get hasShortage => isCounted && varianceQty < -0.0001;
  bool get hasSurplus => isCounted && varianceQty > 0.0001;
  bool get isMatched => isCounted && varianceQty.abs() <= 0.0001;

  StocktakeLine copyWith({
    String? id,
    String? productId,
    String? productCode,
    String? productName,
    String? barcode,
    String? unitName,
    String? merchandisePath,
    double? systemQtySnapshot,
    double? countedQty,
    bool? isCounted,
    double? unitCostSnapshot,
    String? lineNotes,
    bool clearLineNotes = false,
  }) {
    return StocktakeLine(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      barcode: barcode ?? this.barcode,
      unitName: unitName ?? this.unitName,
      merchandisePath: merchandisePath ?? this.merchandisePath,
      systemQtySnapshot: systemQtySnapshot ?? this.systemQtySnapshot,
      countedQty: countedQty ?? this.countedQty,
      isCounted: isCounted ?? this.isCounted,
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
        'merchandisePath': merchandisePath,
        'systemQtySnapshot': systemQtySnapshot,
        'countedQty': countedQty,
        'isCounted': isCounted,
        'unitCostSnapshot': unitCostSnapshot,
        'lineNotes': lineNotes,
      };

  factory StocktakeLine.fromJson(Map<String, dynamic> json) {
    return StocktakeLine(
      id: json['id'] as String,
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      barcode: json['barcode'] as String? ?? '',
      unitName: json['unitName'] as String,
      merchandisePath: json['merchandisePath'] as String? ?? '',
      systemQtySnapshot: (json['systemQtySnapshot'] as num).toDouble(),
      countedQty: (json['countedQty'] as num?)?.toDouble() ?? 0.0,
      isCounted: json['isCounted'] as bool? ?? false,
      unitCostSnapshot: (json['unitCostSnapshot'] as num).toDouble(),
      lineNotes: json['lineNotes'] as String?,
    );
  }
}

/// Immutable Physical Barcode Stocktake Session (`STK000000001`).
@immutable
class StocktakeSession {
  const StocktakeSession({
    required this.id,
    required this.code,
    required this.sessionDate,
    required this.warehouseId,
    required this.warehouseName,
    this.scopeType = StocktakeScopeType.fullWarehouse,
    this.scopeSectorId,
    this.scopeDepartmentId,
    this.scopeGroupId,
    this.scopeLabel = 'المخزن بالكامل',
    this.blindCountMode = false,
    this.status = StocktakeStatus.draft,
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
  final DateTime sessionDate;
  final String warehouseId;
  final String warehouseName;
  final StocktakeScopeType scopeType;
  final String? scopeSectorId;
  final String? scopeDepartmentId;
  final String? scopeGroupId;
  final String scopeLabel;
  final bool blindCountMode;
  final StocktakeStatus status;
  final String? notes;
  final List<StocktakeLine> lines;
  final String createdBy;
  final String? postedBy;
  final DateTime? postedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  static String formatCode(int seq) =>
      'STK${seq.toString().padLeft(9, '0')}';

  int get totalLines => lines.length;
  int get countedLines => lines.where((l) => l.isCounted).length;
  int get uncountedLines => lines.where((l) => !l.isCounted).length;
  int get matchedLines => lines.where((l) => l.isMatched).length;
  int get shortageLines => lines.where((l) => l.hasShortage).length;
  int get surplusLines => lines.where((l) => l.hasSurplus).length;

  double get totalSystemQty =>
      lines.fold<double>(0.0, (s, l) => s + l.systemQtySnapshot);
  double get totalCountedQty =>
      lines.fold<double>(0.0, (s, l) => s + (l.isCounted ? l.countedQty : 0.0));
  double get netVarianceQty =>
      lines.fold<double>(0.0, (s, l) => s + l.varianceQty);

  /// Positive magnitude of all negative (shortage) variances at cost.
  double get shortageCostValue => lines.fold<double>(
        0.0,
        (s, l) => s + (l.hasShortage ? l.varianceCostValue.abs() : 0.0),
      );

  /// Sum of positive (surplus) variances at cost.
  double get surplusCostValue => lines.fold<double>(
        0.0,
        (s, l) => s + (l.hasSurplus ? l.varianceCostValue : 0.0),
      );

  double get netVarianceCostValue =>
      lines.fold<double>(0.0, (s, l) => s + l.varianceCostValue);

  double get totalAbsVarianceCostValue => shortageCostValue + surplusCostValue;

  StocktakeSession copyWith({
    String? id,
    String? code,
    DateTime? sessionDate,
    String? warehouseId,
    String? warehouseName,
    StocktakeScopeType? scopeType,
    String? scopeSectorId,
    bool clearScopeSector = false,
    String? scopeDepartmentId,
    bool clearScopeDepartment = false,
    String? scopeGroupId,
    bool clearScopeGroup = false,
    String? scopeLabel,
    bool? blindCountMode,
    StocktakeStatus? status,
    String? notes,
    bool clearNotes = false,
    List<StocktakeLine>? lines,
    String? createdBy,
    String? postedBy,
    bool clearPostedBy = false,
    DateTime? postedAt,
    bool clearPostedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StocktakeSession(
      id: id ?? this.id,
      code: code ?? this.code,
      sessionDate: sessionDate ?? this.sessionDate,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseName: warehouseName ?? this.warehouseName,
      scopeType: scopeType ?? this.scopeType,
      scopeSectorId:
          clearScopeSector ? null : (scopeSectorId ?? this.scopeSectorId),
      scopeDepartmentId: clearScopeDepartment
          ? null
          : (scopeDepartmentId ?? this.scopeDepartmentId),
      scopeGroupId:
          clearScopeGroup ? null : (scopeGroupId ?? this.scopeGroupId),
      scopeLabel: scopeLabel ?? this.scopeLabel,
      blindCountMode: blindCountMode ?? this.blindCountMode,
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
        'sessionDate': sessionDate.toIso8601String(),
        'warehouseId': warehouseId,
        'warehouseName': warehouseName,
        'scopeType': scopeType.name,
        'scopeSectorId': scopeSectorId,
        'scopeDepartmentId': scopeDepartmentId,
        'scopeGroupId': scopeGroupId,
        'scopeLabel': scopeLabel,
        'blindCountMode': blindCountMode,
        'status': status.name,
        'notes': notes,
        'lines': [for (final l in lines) l.toJson()],
        'createdBy': createdBy,
        'postedBy': postedBy,
        'postedAt': postedAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory StocktakeSession.fromJson(Map<String, dynamic> json) {
    return StocktakeSession(
      id: json['id'] as String,
      code: json['code'] as String,
      sessionDate: DateTime.parse(json['sessionDate'] as String),
      warehouseId: json['warehouseId'] as String,
      warehouseName: json['warehouseName'] as String,
      scopeType: StocktakeScopeType.values.byName(
        json['scopeType'] as String? ?? StocktakeScopeType.fullWarehouse.name,
      ),
      scopeSectorId: json['scopeSectorId'] as String?,
      scopeDepartmentId: json['scopeDepartmentId'] as String?,
      scopeGroupId: json['scopeGroupId'] as String?,
      scopeLabel: json['scopeLabel'] as String? ?? 'المخزن بالكامل',
      blindCountMode: json['blindCountMode'] as bool? ?? false,
      status: StocktakeStatus.values.byName(
        json['status'] as String? ?? StocktakeStatus.draft.name,
      ),
      notes: json['notes'] as String?,
      lines: [
        for (final raw in (json['lines'] as List<dynamic>? ?? const []))
          StocktakeLine.fromJson(raw as Map<String, dynamic>),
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
