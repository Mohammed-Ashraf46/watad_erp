import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

/// Shared semantic color key for master data records (categories, tags, types).
enum MasterSemanticColor {
  emerald('زمردي'),
  teal('أخضر مائل للأزرق'),
  blue('أزرق'),
  indigo('نيلي'),
  amber('كهرماني'),
  rose('وردي');

  const MasterSemanticColor(this.labelAr);
  final String labelAr;

  WatadSemanticPalette resolve(WatadColors colors) {
    return switch (this) {
      MasterSemanticColor.emerald => colors.emerald,
      MasterSemanticColor.teal => colors.teal,
      MasterSemanticColor.blue => colors.blue,
      MasterSemanticColor.indigo => colors.indigo,
      MasterSemanticColor.amber => colors.amber,
      MasterSemanticColor.rose => colors.rose,
    };
  }
}

enum WatadWarehouseType {
  salesFloor('صالة العرض والبيع', MasterSemanticColor.emerald),
  mainStorage('مخزن رئيسي', MasterSemanticColor.blue),
  coldStorage('ثلاجات ومجمدات', MasterSemanticColor.teal),
  damagedReturns('هالك ومرتجعات', MasterSemanticColor.rose),
  kitchenPrep('تجهيز ومطبخ', MasterSemanticColor.amber);

  const WatadWarehouseType(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

@immutable
class WatadWarehouse {
  const WatadWarehouse({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    this.branchName = 'الفرع الرئيسي',
    required this.managerName,
    this.isDefaultPos = false,
    this.isDefaultPurchase = false,
    this.allowNegativeStock = false,
    this.zones = const <String>[],
    this.isActive = true,
    this.notes = '',
  });

  final String id;
  final String code;
  final String name;
  final WatadWarehouseType type;
  final String branchName;
  final String managerName;
  final bool isDefaultPos;
  final bool isDefaultPurchase;
  final bool allowNegativeStock;
  final List<String> zones;
  final bool isActive;
  final String notes;

  WatadWarehouse copyWith({
    String? id,
    String? code,
    String? name,
    WatadWarehouseType? type,
    String? branchName,
    String? managerName,
    bool? isDefaultPos,
    bool? isDefaultPurchase,
    bool? allowNegativeStock,
    List<String>? zones,
    bool? isActive,
    String? notes,
  }) {
    return WatadWarehouse(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      type: type ?? this.type,
      branchName: branchName ?? this.branchName,
      managerName: managerName ?? this.managerName,
      isDefaultPos: isDefaultPos ?? this.isDefaultPos,
      isDefaultPurchase: isDefaultPurchase ?? this.isDefaultPurchase,
      allowNegativeStock: allowNegativeStock ?? this.allowNegativeStock,
      zones: zones ?? this.zones,
      isActive: isActive ?? this.isActive,
      notes: notes ?? this.notes,
    );
  }
}

enum WatadCategoryLevel {
  division('قطاع / نشاط', 'قطاع', 1),
  department('قسم رئيسي', 'قسم', 2),
  group('مجموعة أصناف', 'مجموعة', 3);

  const WatadCategoryLevel(
    this.labelAr,
    this.shortLabelAr,
    this.levelNumber,
  );
  final String labelAr;
  final String shortLabelAr;
  final int levelNumber;

  bool get isSector => this == WatadCategoryLevel.division;
  bool get isDepartment => this == WatadCategoryLevel.department;
  bool get isLeaf => this == WatadCategoryLevel.group;

  WatadCategoryLevel? get childLevel {
    return switch (this) {
      WatadCategoryLevel.division => WatadCategoryLevel.department,
      WatadCategoryLevel.department => WatadCategoryLevel.group,
      WatadCategoryLevel.group => null,
    };
  }
}

enum WatadSectorNature {
  food('غذائي', MasterSemanticColor.emerald),
  nonFood('غير غذائي', MasterSemanticColor.blue),
  freshKitchen('تجهيز ومطعم', MasterSemanticColor.amber),
  serviceOperational('أدوات تشغيل وخدمي', MasterSemanticColor.indigo);

  const WatadSectorNature(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

@immutable
class WatadCategoryNode {
  const WatadCategoryNode({
    required this.id,
    required this.code,
    required this.nameAr,
    this.nameEn = '',
    this.parentId,
    required this.level,
    required this.sectorNature,
    required this.semanticColorKey,
    this.targetMarginPercent,
    this.defaultVatPercent,
    this.isActive = true,
    this.mockProductCount = 0,
  });

  final String id;
  final String code;
  final String nameAr;
  final String nameEn;
  final String? parentId;
  final WatadCategoryLevel level;
  final WatadSectorNature sectorNature;
  final MasterSemanticColor semanticColorKey;
  final double? targetMarginPercent;
  final double? defaultVatPercent;
  final bool isActive;
  final int mockProductCount;

  WatadCategoryNode copyWith({
    String? id,
    String? code,
    String? nameAr,
    String? nameEn,
    String? parentId,
    bool clearParent = false,
    WatadCategoryLevel? level,
    WatadSectorNature? sectorNature,
    MasterSemanticColor? semanticColorKey,
    double? targetMarginPercent,
    bool clearMargin = false,
    double? defaultVatPercent,
    bool clearVat = false,
    bool? isActive,
    int? mockProductCount,
  }) {
    return WatadCategoryNode(
      id: id ?? this.id,
      code: code ?? this.code,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      parentId: clearParent ? null : (parentId ?? this.parentId),
      level: level ?? this.level,
      sectorNature: sectorNature ?? this.sectorNature,
      semanticColorKey: semanticColorKey ?? this.semanticColorKey,
      targetMarginPercent: clearMargin
          ? null
          : (targetMarginPercent ?? this.targetMarginPercent),
      defaultVatPercent:
          clearVat ? null : (defaultVatPercent ?? this.defaultVatPercent),
      isActive: isActive ?? this.isActive,
      mockProductCount: mockProductCount ?? this.mockProductCount,
    );
  }
}

enum WatadUnitKind {
  count('عددي', MasterSemanticColor.blue),
  weight('وزني', MasterSemanticColor.teal),
  volume('حجمي', MasterSemanticColor.indigo);

  const WatadUnitKind(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

@immutable
class WatadUnit {
  const WatadUnit({
    required this.id,
    required this.code,
    required this.nameAr,
    required this.shortSymbol,
    required this.unitKind,
    required this.allowFractions,
    this.isActive = true,
  });

  final String id;
  final String code;
  final String nameAr;
  final String shortSymbol;
  final WatadUnitKind unitKind;
  final bool allowFractions;
  final bool isActive;

  WatadUnit copyWith({
    String? id,
    String? code,
    String? nameAr,
    String? shortSymbol,
    WatadUnitKind? unitKind,
    bool? allowFractions,
    bool? isActive,
  }) {
    return WatadUnit(
      id: id ?? this.id,
      code: code ?? this.code,
      nameAr: nameAr ?? this.nameAr,
      shortSymbol: shortSymbol ?? this.shortSymbol,
      unitKind: unitKind ?? this.unitKind,
      allowFractions: allowFractions ?? this.allowFractions,
      isActive: isActive ?? this.isActive,
    );
  }
}

@immutable
class WatadBrand {
  const WatadBrand({
    required this.id,
    required this.code,
    required this.nameAr,
    this.nameEn = '',
    this.countryOrNote = '',
    this.isActive = true,
    this.mockProductCount = 0,
  });

  final String id;
  final String code;
  final String nameAr;
  final String nameEn;
  final String countryOrNote;
  final bool isActive;
  final int mockProductCount;

  WatadBrand copyWith({
    String? id,
    String? code,
    String? nameAr,
    String? nameEn,
    String? countryOrNote,
    bool? isActive,
    int? mockProductCount,
  }) {
    return WatadBrand(
      id: id ?? this.id,
      code: code ?? this.code,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      countryOrNote: countryOrNote ?? this.countryOrNote,
      isActive: isActive ?? this.isActive,
      mockProductCount: mockProductCount ?? this.mockProductCount,
    );
  }
}

@immutable
class WatadTag {
  const WatadTag({
    required this.id,
    required this.name,
    required this.semanticColorKey,
    this.description = '',
    this.isActive = true,
    this.mockProductCount = 0,
  });

  final String id;
  final String name;
  final MasterSemanticColor semanticColorKey;
  final String description;
  final bool isActive;
  final int mockProductCount;

  WatadTag copyWith({
    String? id,
    String? name,
    MasterSemanticColor? semanticColorKey,
    String? description,
    bool? isActive,
    int? mockProductCount,
  }) {
    return WatadTag(
      id: id ?? this.id,
      name: name ?? this.name,
      semanticColorKey: semanticColorKey ?? this.semanticColorKey,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      mockProductCount: mockProductCount ?? this.mockProductCount,
    );
  }
}
