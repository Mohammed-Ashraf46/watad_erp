import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../master_data/models/master_data_models.dart';

enum WatadProductType {
  standard('صنف مخزني', MasterSemanticColor.blue),
  weighted('صنف ميزان (PLU)', MasterSemanticColor.teal),
  bundle('مجمع / كومبو', MasterSemanticColor.indigo),
  service('صنف خدمي', MasterSemanticColor.amber);

  const WatadProductType(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

enum ItemCodeGenerationMode {
  pureSequential('ترقيم تسلسلي رقمي (10001)'),
  groupPrefixed('ترقيم بادئة المجموعة (3660001)');

  const ItemCodeGenerationMode(this.labelAr);
  final String labelAr;
}

enum StockHealthStatus {
  healthy('متوفر', MasterSemanticColor.emerald),
  low('نقص', MasterSemanticColor.amber),
  critical('حرج', MasterSemanticColor.rose),
  outOfStock('نفذ', MasterSemanticColor.rose);

  const StockHealthStatus(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

@immutable
class ProductBarcodeEntry {
  const ProductBarcodeEntry({
    required this.barcode,
    this.variantLabel,
    this.isPrimary = false,
  });

  final String barcode;
  final String? variantLabel;
  final bool isPrimary;

  ProductBarcodeEntry copyWith({
    String? barcode,
    String? variantLabel,
    bool? isPrimary,
  }) {
    return ProductBarcodeEntry(
      barcode: barcode ?? this.barcode,
      variantLabel: variantLabel ?? this.variantLabel,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }
}

@immutable
class ProductUnitConfig {
  const ProductUnitConfig({
    required this.id,
    required this.unitId,
    required this.conversionFactor,
    this.isBaseUnit = false,
    this.isDefaultPurchase = false,
    this.isDefaultSale = false,
    required this.salePrice,
    this.wholesalePrice,
    this.promoPrice,
    this.promoStartDate,
    this.promoEndDate,
    this.barcodes = const <ProductBarcodeEntry>[],
  });

  final String id;
  final String unitId;
  final double conversionFactor;
  final bool isBaseUnit;
  final bool isDefaultPurchase;
  final bool isDefaultSale;
  final double salePrice;
  final double? wholesalePrice;
  final double? promoPrice;
  final DateTime? promoStartDate;
  final DateTime? promoEndDate;
  final List<ProductBarcodeEntry> barcodes;

  ProductUnitConfig copyWith({
    String? id,
    String? unitId,
    double? conversionFactor,
    bool? isBaseUnit,
    bool? isDefaultPurchase,
    bool? isDefaultSale,
    double? salePrice,
    double? wholesalePrice,
    double? promoPrice,
    DateTime? promoStartDate,
    DateTime? promoEndDate,
    List<ProductBarcodeEntry>? barcodes,
  }) {
    return ProductUnitConfig(
      id: id ?? this.id,
      unitId: unitId ?? this.unitId,
      conversionFactor: conversionFactor ?? this.conversionFactor,
      isBaseUnit: isBaseUnit ?? this.isBaseUnit,
      isDefaultPurchase: isDefaultPurchase ?? this.isDefaultPurchase,
      isDefaultSale: isDefaultSale ?? this.isDefaultSale,
      salePrice: salePrice ?? this.salePrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      promoPrice: promoPrice ?? this.promoPrice,
      promoStartDate: promoStartDate ?? this.promoStartDate,
      promoEndDate: promoEndDate ?? this.promoEndDate,
      barcodes: barcodes ?? this.barcodes,
    );
  }
}

@immutable
class ProductWarehouseStock {
  const ProductWarehouseStock({
    required this.warehouseId,
    required this.currentQty,
    this.minStock = 0,
    this.criticalStock = 0,
    this.maxStock = 0,
    this.reorderQty = 0,
    this.shelfLocation,
  });

  final String warehouseId;
  final double currentQty;
  final double minStock;
  final double criticalStock;
  final double maxStock;
  final double reorderQty;
  final String? shelfLocation;
}

@immutable
class BundleComponent {
  const BundleComponent({
    required this.componentProductId,
    required this.qtyInBaseUnit,
  });

  final String componentProductId;
  final double qtyInBaseUnit;
}

@immutable
class ProductSupplierLink {
  const ProductSupplierLink({
    required this.supplierName,
    required this.supplierItemCode,
    required this.lastCostFromSupplier,
    this.isPrimary = false,
  });

  final String supplierName;
  final String supplierItemCode;
  final double lastCostFromSupplier;
  final bool isPrimary;
}

@immutable
class ProductPosControls {
  const ProductPosControls({
    this.allowBelowCost = false,
    this.allowManualDiscount = true,
    this.allowCashierPriceEdit = false,
    this.autoShelfLabelOnPriceChange = true,
    this.salesBlocked = false,
    this.purchasesBlocked = false,
  });

  final bool allowBelowCost;
  final bool allowManualDiscount;
  final bool allowCashierPriceEdit;
  final bool autoShelfLabelOnPriceChange;
  final bool salesBlocked;
  final bool purchasesBlocked;
}

@immutable
class WatadProduct {
  const WatadProduct({
    required this.id,
    required this.itemCode,
    required this.nameAr,
    this.receiptShortName = '',
    this.nameEn = '',
    required this.type,
    required this.categoryId,
    this.brandId,
    this.tagIds = const <String>[],
    this.imagePath,
    this.internalNotes = '',
    this.cashierNotes = '',
    required this.averageCost,
    required this.lastNetCost,
    required this.lastOrderCost,
    required this.standardCost,
    this.vatPercent = 14.0,
    this.pluCode,
    this.scaleSoldByWeight = false,
    this.trackExpiry = false,
    this.expiryAlertDays = 0,
    this.stagnantAlertDays = 30,
    required this.units,
    this.warehouseStocks = const <ProductWarehouseStock>[],
    this.bundleComponents = const <BundleComponent>[],
    this.suppliers = const <ProductSupplierLink>[],
    this.posControls = const ProductPosControls(),
    this.isActive = true,
    required this.updatedAt,
  });

  final String id;
  final String itemCode;
  final String nameAr;
  final String receiptShortName;
  final String nameEn;
  final WatadProductType type;
  final String categoryId;
  final String? brandId;
  final List<String> tagIds;
  final String? imagePath;
  final String internalNotes;
  final String cashierNotes;
  final double averageCost;
  final double lastNetCost;
  final double lastOrderCost;
  final double standardCost;
  final double vatPercent;
  final String? pluCode;
  final bool scaleSoldByWeight;
  final bool trackExpiry;
  final int expiryAlertDays;
  final int stagnantAlertDays;
  final List<ProductUnitConfig> units;
  final List<ProductWarehouseStock> warehouseStocks;
  final List<BundleComponent> bundleComponents;
  final List<ProductSupplierLink> suppliers;
  final ProductPosControls posControls;
  final bool isActive;
  final DateTime updatedAt;

  ProductUnitConfig get baseUnit {
    for (final u in units) {
      if (u.isBaseUnit) return u;
    }
    return units.first;
  }

  double get totalStock =>
      warehouseStocks.fold<double>(0, (sum, w) => sum + w.currentQty);

  int get totalBarcodesCount =>
      units.fold<int>(0, (sum, u) => sum + u.barcodes.length);

  String get primarySupplierName {
    if (suppliers.isEmpty) return 'غير محدد';
    final primary = suppliers.cast<ProductSupplierLink?>().firstWhere(
          (s) => s?.isPrimary ?? false,
          orElse: () => null,
        );
    return (primary ?? suppliers.first).supplierName;
  }

  int get extraSuppliersCount => (suppliers.length - 1).clamp(0, 99);

  /// Formats a numeric value with thousands commas and 2 decimal places.
  static String formatNumber(double value, {int decimals = 2}) {
    final abs = value.abs();
    final fixed = abs.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final sign = value < 0 ? '-' : '';
    return decimals > 0 ? '$sign${buf.toString()}.${parts[1]}' : '$sign${buf.toString()}';
  }

  bool isPromoActive(ProductUnitConfig unit, {DateTime? now}) {
    if (unit.promoPrice == null) return false;
    final ref = now ?? DateTime.now();
    if (unit.promoStartDate != null && ref.isBefore(unit.promoStartDate!)) {
      return false;
    }
    if (unit.promoEndDate != null && ref.isAfter(unit.promoEndDate!)) {
      return false;
    }
    return true;
  }

  double effectiveSalePrice(ProductUnitConfig unit) {
    return isPromoActive(unit) ? unit.promoPrice! : unit.salePrice;
  }

  bool isBelowCost(ProductUnitConfig unit) {
    final unitCost = math.max(averageCost, lastNetCost) * unit.conversionFactor;
    return effectiveSalePrice(unit) < unitCost;
  }

  double profitMarginPercent(ProductUnitConfig unit) {
    final price = effectiveSalePrice(unit);
    if (price <= 0) return 0;
    final unitCost = math.max(averageCost, lastNetCost) * unit.conversionFactor;
    return ((price - unitCost) / price) * 100;
  }

  StockHealthStatus get stockHealthStatus {
    if (type == WatadProductType.service) return StockHealthStatus.healthy;
    final total = totalStock;
    if (total <= 0) return StockHealthStatus.outOfStock;
    final totalCritical = warehouseStocks.fold<double>(
      0,
      (sum, w) => sum + w.criticalStock,
    );
    if (totalCritical > 0 && total <= totalCritical) {
      return StockHealthStatus.critical;
    }
    final totalMin = warehouseStocks.fold<double>(
      0,
      (sum, w) => sum + w.minStock,
    );
    if (totalMin > 0 && total <= totalMin) {
      return StockHealthStatus.low;
    }
    return StockHealthStatus.healthy;
  }

  WatadProduct copyWith({
    String? id,
    String? itemCode,
    String? nameAr,
    String? receiptShortName,
    String? nameEn,
    WatadProductType? type,
    String? categoryId,
    String? brandId,
    bool clearBrand = false,
    List<String>? tagIds,
    String? imagePath,
    String? internalNotes,
    String? cashierNotes,
    double? averageCost,
    double? lastNetCost,
    double? lastOrderCost,
    double? standardCost,
    double? vatPercent,
    String? pluCode,
    bool? scaleSoldByWeight,
    bool? trackExpiry,
    int? expiryAlertDays,
    int? stagnantAlertDays,
    List<ProductUnitConfig>? units,
    List<ProductWarehouseStock>? warehouseStocks,
    List<BundleComponent>? bundleComponents,
    List<ProductSupplierLink>? suppliers,
    ProductPosControls? posControls,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return WatadProduct(
      id: id ?? this.id,
      itemCode: itemCode ?? this.itemCode,
      nameAr: nameAr ?? this.nameAr,
      receiptShortName: receiptShortName ?? this.receiptShortName,
      nameEn: nameEn ?? this.nameEn,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      brandId: clearBrand ? null : (brandId ?? this.brandId),
      tagIds: tagIds ?? this.tagIds,
      imagePath: imagePath ?? this.imagePath,
      internalNotes: internalNotes ?? this.internalNotes,
      cashierNotes: cashierNotes ?? this.cashierNotes,
      averageCost: averageCost ?? this.averageCost,
      lastNetCost: lastNetCost ?? this.lastNetCost,
      lastOrderCost: lastOrderCost ?? this.lastOrderCost,
      standardCost: standardCost ?? this.standardCost,
      vatPercent: vatPercent ?? this.vatPercent,
      pluCode: pluCode ?? this.pluCode,
      scaleSoldByWeight: scaleSoldByWeight ?? this.scaleSoldByWeight,
      trackExpiry: trackExpiry ?? this.trackExpiry,
      expiryAlertDays: expiryAlertDays ?? this.expiryAlertDays,
      stagnantAlertDays: stagnantAlertDays ?? this.stagnantAlertDays,
      units: units ?? this.units,
      warehouseStocks: warehouseStocks ?? this.warehouseStocks,
      bundleComponents: bundleComponents ?? this.bundleComponents,
      suppliers: suppliers ?? this.suppliers,
      posControls: posControls ?? this.posControls,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
